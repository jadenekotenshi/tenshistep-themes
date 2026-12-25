#!/bin/sh
# Install TenshiSTEP. Run as your normal user.
#   ./install.sh            build the plugins, install the desktop theme for this user
#   ./install.sh --login    also install the SDDM and Plymouth themes (system-wide)
#   ./install.sh --apply    switch this session to TenshiSTEP (replaces your panels, after a backup)
#   ./install.sh --metal    the same look in brushed steel; keeps your panels if you use TenshiSTEP already.
#                           --metal-remove goes back to the plain grey one
#                           --login and --grub follow the kind in use, so run them after switching
#   ./install.sh --grub     install the GRUB theme only (system-wide); --grub-remove takes it away again
#   ./install.sh --flatpak  let Flatpak programs read the GTK theme; --apply does this too
#   ./install.sh --dock     add a dock at the right: monitor tiles, and Window Maker dockapps; --dock-remove
#   ./install.sh --remove   take the per-user files away again
# Plugins and login/boot themes need root; sudo is used for those steps only.
set -eu
cd "$(dirname "$0")"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
# --login and --grub install the kind the desktop uses: grey, unless TenshiSTEP Metal is on.
kind=""; case "$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null)" in org.tenshistep.metal) kind=-Metal ;; esac
# The programs that start the lock screen, on Wayland and on X11.
lockers="plasma-kwin_wayland plasma-ksmserver"
gtk_theme() {   # tell GTK 3, GTK 4 and GTK's Wayland settings which theme to use
    for v in 3.0 4.0; do kwriteconfig6 --file "gtk-$v/settings.ini" --group Settings --key gtk-theme-name "$1"
        # Scrollers that stay in view and have a place of their own, as in 4.2.
        if [ "$1" != Breeze ]; then kwriteconfig6 --file "gtk-$v/settings.ini" --group Settings --key gtk-overlay-scrolling false
        else kwriteconfig6 --file "gtk-$v/settings.ini" --group Settings --key gtk-overlay-scrolling --delete; fi
    done
    dbus-send --session --type=method_call --dest=org.kde.GtkConfig /GtkConfig org.kde.GtkConfig.setGtkTheme "string:$1" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "$1" 2>/dev/null || true
}
# libadwaita programs ignore GTK themes and read only the user's own style sheet, so
# add one line there. Everything else in that file stays.
adwaita() {   # a theme's name | off
    f="$cfg/gtk-4.0/gtk.css"
    if [ -L "$f" ]; then echo "Left $f alone because it is a link; libadwaita programs keep their own look."; return; fi
    [ -f "$f" ] || { [ "$1" = off ] && return; mkdir -p "$cfg/gtk-4.0"; : > "$f"; }
    rest="$(grep -v 'themes/TenshiSTEP\(-Metal\)\{0,1\}/gtk-4.0/adwaita.css' "$f" || true)"
    if [ "$1" != off ]; then printf '@import url("file://%s/themes/%s/gtk-4.0/adwaita.css"); /* TenshiSTEP */\n%s\n' "$data" "$1" "$rest" > "$f"
    elif [ -n "$rest" ]; then printf '%s\n' "$rest" > "$f"; else rm -f "$f"; fi
}
# Flatpak programs see only what they are given. Let them read the theme and the GTK 4 settings, and
# nothing else: gtk-3.0 also holds the user's folder bookmarks. The desktop tells them the theme's name
# itself, but not that scrollers stay in view, hence the variable. GTK looks in ~/.themes, since a
# sandbox has a ~/.local/share of its own. What was added is noted down, to take back only that.
flatpak_theme() {   # on | off
    noted="$data/tenshistep-flatpak"; global="${FLATPAK_USER_DIR:-$data/flatpak}/overrides/global"
    if [ "$1" = on ]; then
        command -v flatpak >/dev/null || return 0
        mkdir -p "$HOME/.themes"
        for t in TenshiSTEP TenshiSTEP-Metal; do
            [ -e "$HOME/.themes/$t" ] && [ ! -L "$HOME/.themes/$t" ] || ln -sfn "$data/themes/$t" "$HOME/.themes/$t"
        done
        for p in xdg-data/themes/TenshiSTEP:ro "~/.themes/TenshiSTEP:ro" xdg-data/themes/TenshiSTEP-Metal:ro "~/.themes/TenshiSTEP-Metal:ro" xdg-config/gtk-4.0:ro; do
            if grep '^filesystems=' "$global" 2>/dev/null | tr '=' ';' | grep -qF ";$p;"; then continue; fi
            flatpak override --user --filesystem="$p"
            echo "$p" >> "$noted"
        done
        if ! grep -q '^GTK_OVERLAY_SCROLLING=' "$global" 2>/dev/null; then
            flatpak override --user --env=GTK_OVERLAY_SCROLLING=0
            echo GTK_OVERLAY_SCROLLING=0 >> "$noted"
        fi
        echo "Flatpak programs can now read the GTK theme; restart any that are open."
    else
        for t in TenshiSTEP TenshiSTEP-Metal; do [ ! -L "$HOME/.themes/$t" ] || rm -f "$HOME/.themes/$t"; done
        rmdir "$HOME/.themes" 2>/dev/null || true
        [ -f "$noted" ] || return 0
        if [ -f "$global" ]; then
            awk 'NR == FNR { ours[$0]; next }
                $0 in ours { next }
                /^filesystems=/ { n = split(substr($0, 13), a, ";"); s = ""
                    for (i = 1; i <= n; i++) if (a[i] != "" && !(a[i] in ours)) s = s a[i] ";"
                    if (s != "") print "filesystems=" s; next }
                { print }' "$noted" "$global" > "$global.new" && mv "$global.new" "$global"
            if ! grep -q = "$global"; then rm -f "$global"; fi
        fi
        rm -f "$noted"
    fi
}
# Plymouth stays hidden unless the kernel is started with "splash", which Debian leaves out, and
# also when there is a serial console, as in many VMs. Say how to add what is missing; change nothing.
boot_options() {
    now=" $(cat /proc/cmdline) "; want=""
    case "$now" in *" splash "*) ;; *) want=" splash" ;; esac
    if grep -qE '(^| )(ttyS|ttyAMA|hvc)' /sys/class/tty/console/active 2>/dev/null; then
        case "$now" in *" plymouth.ignore-serial-consoles "*) ;; *) want="$want plymouth.ignore-serial-consoles" ;; esac
    fi
    [ -n "$want" ] || return 0
    echo
    echo "The boot panel will not show yet: this system was started without$want."
    if [ -f /boot/refind_linux.conf ]; then
        echo "If you start with rEFInd, add that to the options in /boot/refind_linux.conf and restart."
    fi
    if [ -f /etc/default/grub ]; then
        line="$(grep '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub | tail -1 | tr "\"'" '  ') "
        missing=""
        for o in $want; do case "$line" in *" $o "*) ;; *) missing="$missing $o" ;; esac; done
        if [ -z "$missing" ]; then
            echo "GRUB's settings have it already. If you start with GRUB, run this and restart:"
        else
            echo "If you start with GRUB, run these and restart (the old settings stay in /etc/default/grub.bak):"
            echo "  sudo sed -i.bak '/^GRUB_CMDLINE_LINUX_DEFAULT=/s/\"\$/$missing\"/' /etc/default/grub"
        fi
        echo "  sudo update-grub"
    elif [ ! -f /boot/refind_linux.conf ]; then
        echo "Add that to the kernel options in your boot loader's settings and restart."
    fi
}
# The dock is a panel of its own with one widget in it; the widget starts tenshistep-dock for the dockapps.
layout="$cfg/plasma-org.kde.plasma.desktop-appletsrc"
has_dock() { grep -q '^plugin=org.tenshistep.monitor$' "$layout" 2>/dev/null; }
in_plasma() { dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$1" >/dev/null; }
dock() {   # on | off
    if [ "$1" = on ]; then in_plasma '
        if (!panels().some(p => p.widgets("org.tenshistep.monitor").length > 0)) {
            var dock = new Panel;
            dock.location = "right"; dock.alignment = "left"; dock.lengthMode = "fit";   // at the right, from the top down
            dock.floating = false; dock.hiding = "none"; dock.height = 72;
            dock.addWidget("org.tenshistep.monitor");
            var front = panels().filter(p => p.widgets("org.tenshistep.frontpanel").length > 0)[0];
            if (front) dock.screen = front.screen;       // or it goes to whichever screen is active
        }'
    else in_plasma '
        panels().forEach(p => {
            var ours = p.widgets("org.tenshistep.monitor");
            if (ours.length > 0 && p.widgets().length === ours.length) p.remove(); else ours.forEach(w => w.remove());
        })'
    fi
}
put() { mkdir -p "$2"; rm -rf "${2:?}/$(basename "$1")"; cp -R "$1" "$2/"; }

if [ "${1:-}" = "--remove" ]; then
    case "$(kreadconfig6 --file gtk-3.0/settings.ini --group Settings --key gtk-theme-name)" in TenshiSTEP*) gtk_theme Breeze ;; esac
    adwaita off
    flatpak_theme off
    if has_dock; then dock off 2>/dev/null || true; fi
    for u in $lockers; do rm -f "$cfg/systemd/user/$u.service.d/tenshistep-lock.conf"; rmdir "$cfg/systemd/user/$u.service.d" 2>/dev/null || true; done
    systemctl --user daemon-reload 2>/dev/null || true
    [ ! -L "$HOME/.icons/TenshiSTEP-Pointers" ] || rm -f "$HOME/.icons/TenshiSTEP-Pointers"
    rm -rf "$data/themes/TenshiSTEP-Metal" "$data/plasma/shells/org.tenshistep.lockscreen.metal" "$data/plasma/desktoptheme/TenshiSTEP-Metal" "$data/plasma/look-and-feel/org.tenshistep.metal" "$data/color-schemes/TenshiSTEPMetal.colors"
    rm -rf "$data/themes/TenshiSTEP" "$data/icons/TenshiSTEP-Pointers" "$data/plasma/shells/org.tenshistep.lockscreen"
    rm -rf "$data/icons/TenshiSTEP" "$data/plasma/desktoptheme/TenshiSTEP" "$data/wallpapers/TenshiSTEP" \
        "$data/plasma/plasmoids/org.tenshistep.frontpanel" "$data/plasma/plasmoids/org.tenshistep.taskbar" "$data/plasma/plasmoids/org.tenshistep.monitor" "$cfg/tenshistep-dock" "$data/plasma/look-and-feel/org.tenshistep.desktop" \
        "$data/color-schemes/TenshiSTEP.colors" "$data/konsole/TenshiSTEP.colorscheme" "$data/konsole/TenshiSTEP.profile"
    echo "Removed the per-user files. Choose another Global Theme in System Settings."
    exit 0
fi

if [ "${1:-}" = "--dock" ]; then
    if [ ! -d "$data/plasma/plasmoids/org.tenshistep.monitor" ]; then echo "Run ./install.sh first; nothing was changed."; exit 1; fi
    if ! dock on; then echo "Plasma did not answer; run this from inside a Plasma session."; exit 1; fi
    echo "Added the dock. Right-click a monitor tile to choose tiles or add a dockapp."
    if [ "${XDG_SESSION_TYPE:-}" = x11 ]; then echo "If the taskbar covers its top, log out and in once; Plasma then makes room."; fi
    if ! command -v tenshistep-dock >/dev/null; then echo "The part that holds dockapps was not built, so there are only monitors; it needs libxcb1-dev."; fi
    exit 0
fi
if [ "${1:-}" = "--dock-remove" ]; then
    if ! dock off; then echo "Plasma did not answer; run this from inside a Plasma session."; exit 1; fi
    echo "Removed the dock. Its dockapps are still listed in $cfg/tenshistep-dock, in case you add it again."
    exit 0
fi

if [ "${1:-}" = "--flatpak" ]; then
    if ! command -v flatpak >/dev/null; then echo "Flatpak is not installed; nothing was changed."; exit 1; fi
    if [ ! -d "$data/themes/TenshiSTEP" ]; then echo "Run ./install.sh first; nothing was changed."; exit 1; fi
    flatpak_theme on
    exit 0
fi

case "${1:-}" in --apply | --metal | --metal-remove)
    theme=TenshiSTEP; look=org.tenshistep.desktop; shell=org.tenshistep.lockscreen; reset=--resetLayout
    if [ "$1" = --metal ]; then theme=TenshiSTEP-Metal; look=org.tenshistep.metal; shell=$shell.metal; fi
    if [ ! -d "$data/plasma/look-and-feel/$look" ]; then echo "Run ./install.sh first; nothing was changed."; exit 1; fi
    # Going from one TenshiSTEP to the other, the panels are right already and may have been changed since.
    if [ "$1" != --apply ] && grep -q '^plugin=org.tenshistep.frontpanel$' "$layout" 2>/dev/null; then reset=; fi
    # Plasma treats fonts and title bar buttons as optional parts of a global
    # theme and skips them, so set them here.
    if [ -n "$reset" ] && has_dock; then docked=y; else docked=; fi
    if [ -n "$reset" ] && [ -f "$layout" ]; then
        cp "$layout" "$layout.before-tenshistep.$(date +%Y%m%d%H%M%S)"
        echo "Your panel layout was saved next to $layout"
    fi
    sans="Nimbus Sans"
    set_font() { kwriteconfig6 --file kdeglobals --group "$1" --key "$2" "$3"; }
    for k in font menuFont toolBarFont; do set_font General $k "$sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
    set_font General smallestReadableFont "$sans,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    set_font General fixed "Liberation Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    set_font WM activeFont "$sans,9,-1,5,700,0,0,0,0,0,0,0,0,0,0,1"
    deco() { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key "$1" "$2"; }
    deco ButtonsOnLeft I
    deco ButtonsOnRight X
    gtk_theme "$theme"
    adwaita "$theme"
    flatpak_theme on
    # Plasma picks the lock screen by shell package, and the desktop reads the same setting.
    # So set it only for the programs that lock the screen; the desktop's shell stays as it is.
    for u in $lockers; do
        mkdir -p "$cfg/systemd/user/$u.service.d"
        printf '[Service]\nEnvironment=PLASMA_DEFAULT_SHELL=%s\n' "$shell" > "$cfg/systemd/user/$u.service.d/tenshistep-lock.conf"
    done
    systemctl --user daemon-reload 2>/dev/null || true
    plasma-apply-lookandfeel -a "$look" $reset
    if [ -n "$docked" ]; then sleep 2; dock on || echo "The dock could not be put back; run ./install.sh --dock."; fi
    dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig 2>/dev/null || true
    # Plasma reads its own style only when it starts. This restarts the panels, not the programs.
    # After a few restarts in a row systemd would refuse to start them again, hence the reset.
    if [ "$1" != --apply ]; then systemctl --user reset-failed plasma-plasmashell.service 2>/dev/null || true; systemctl --user try-restart plasma-plasmashell.service 2>/dev/null || true; fi
    echo "Applied. Log out and in once so every running program picks up the fonts, widgets, pointers and lock screen."
    # These are for the whole computer, so they are not changed along with one user's desktop.
    if [ "$kind" != "${theme#TenshiSTEP}" ]; then
        if [ -f /etc/sddm.conf.d/tenshistep.conf ]; then echo "To have the login window and boot panel match: ./install.sh --login"; fi
        if [ -f /etc/default/grub.d/tenshistep.cfg ]; then echo "To have the GRUB menu match: ./install.sh --grub"; fi
    fi
    exit 0
esac

# GRUB reads this file after /etc/default/grub, so the settings there stay as they are.
grub_conf=/etc/default/grub.d/tenshistep.cfg; grub_themes=/boot/grub/themes
if [ "${1:-}" = "--grub-remove" ]; then
    sudo rm -rf "$grub_conf" "$grub_themes/TenshiSTEP"
    sudo update-grub
    echo "Removed the GRUB theme."
    exit 0
fi
if [ "${1:-}" = "--grub" ]; then
    PATH="$PATH:/usr/sbin"
    if [ ! -f /etc/default/grub ] || ! command -v update-grub >/dev/null || ! command -v grub-mkfont >/dev/null; then
        echo "GRUB is not set up on this system; nothing was changed."; exit 1
    fi
    font="$(fc-match -f '%{file}' 'Nimbus Sans:style=Regular:fontformat=CFF')"
    case "$font" in *NimbusSans-Regular*) ;; *) echo "Install fonts-urw-base35 first; nothing was changed."; exit 1 ;; esac
    # GRUB cannot scale a theme. The kernel starts in the mode GRUB leaves, and logs its height.
    high="$(sudo journalctl -k -b --no-pager 2>/dev/null | sed -nE 's/.*(efifb: mode is |mode=)[0-9]+x([0-9]+)x.*/\2/p' | head -1)"
    # Some drivers log nothing; on a real computer the screen's own size is then the likely one.
    if [ -z "$high" ] && ! systemd-detect-virt -q 2>/dev/null; then
        high="$(cat /sys/class/drm/*/modes 2>/dev/null | sed -n 's/^[0-9]*x\([0-9]*\).*/\1/p' | sort -n | tail -1)"
    fi
    k=1; from=grub/TenshiSTEP$kind
    if [ "${high:-0}" -ge 2000 ]; then k=2; from=grub/TenshiSTEP$kind-2x; fi
    new="$(mktemp -d)"; trap 'rm -rf "$new"' EXIT
    cp "$from"/* "$new/"
    for px in 12 14; do grub-mkfont -n TenshiSTEP -s $((px * k)) -o "$new/sans$px.pf2" "$font" >/dev/null 2>&1; done   # it grumbles about one odd glyph
    grub-mkfont -n "TenshiSTEP Thin" -s $((3 * k)) -r 0x20-0x7e -o "$new/thin.pf2" "$font"   # for the bar
    sudo mkdir -p "$grub_themes" /etc/default/grub.d
    sudo rm -rf "$grub_themes/TenshiSTEP"
    sudo cp -R "$new" "$grub_themes/TenshiSTEP"
    sudo chmod -R u=rwX,go=rX "$grub_themes/TenshiSTEP"
    # The second picture is for the command line and the lines shown while Linux loads.
    printf 'GRUB_THEME=%s/theme.txt\nGRUB_BACKGROUND=%s/backdrop.png\n' "$grub_themes/TenshiSTEP" "$grub_themes/TenshiSTEP" | sudo tee "$grub_conf" >/dev/null
    sudo update-grub
    echo
    echo "Installed the GRUB theme; it shows the next time you start. To undo: ./install.sh --grub-remove"
    if grep -qE '^GRUB_TERMINAL(_OUTPUT)?=.*(console|serial)' /etc/default/grub; then
        echo "GRUB_TERMINAL in /etc/default/grub asks for a text menu, so the theme will not show until that line is removed."
    fi
    if grep -qE '^GRUB_TIMEOUT(=.?0|_STYLE=.?(hidden|countdown))' /etc/default/grub; then
        echo "GRUB is set to start without showing its menu. Hold Shift or press Esc while starting to see it."
    fi
    exit 0
fi

if [ -z "${TENSHISTEP_SKIP_BUILD:-}" ]; then
    build="${XDG_CACHE_HOME:-$HOME/.cache}/tenshistep-build"
    cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
    cmake --build "$build"
    sudo cmake --install "$build"
fi

put icons/TenshiSTEP "$data/icons"
put cursors/TenshiSTEP-Pointers "$data/icons"
# X11 programs look for pointers here and not in ~/.local/share.
mkdir -p "$HOME/.icons"; ln -sfn "$data/icons/TenshiSTEP-Pointers" "$HOME/.icons/TenshiSTEP-Pointers"
put gtk/TenshiSTEP "$data/themes"
put gtk/TenshiSTEP-Metal "$data/themes"
put lockscreen/org.tenshistep.lockscreen "$data/plasma/shells"
# The metal ones are the same screens with a few files of their own on top.
over() { rm -rf "$3"; mkdir -p "$3"; cp -R "$1/." "$3/"; cp -R "$2/." "$3/"; }
over lockscreen/org.tenshistep.lockscreen lockscreen/org.tenshistep.lockscreen.metal "$data/plasma/shells/org.tenshistep.lockscreen.metal"
put plasma/desktoptheme/TenshiSTEP "$data/plasma/desktoptheme"
put plasma/desktoptheme/TenshiSTEP-Metal "$data/plasma/desktoptheme"
put plasma/plasmoids/org.tenshistep.frontpanel "$data/plasma/plasmoids"
put plasma/plasmoids/org.tenshistep.taskbar "$data/plasma/plasmoids"
put plasma/plasmoids/org.tenshistep.monitor "$data/plasma/plasmoids"
put plasma/look-and-feel/org.tenshistep.desktop "$data/plasma/look-and-feel"
over plasma/look-and-feel/org.tenshistep.desktop plasma/look-and-feel/org.tenshistep.metal "$data/plasma/look-and-feel/org.tenshistep.metal"
# For screens plugged in later: the layout only colours those present when it is applied.
put plasma/wallpapers/TenshiSTEP "$data/wallpapers"
put color-schemes/TenshiSTEP.colors "$data/color-schemes"
put color-schemes/TenshiSTEPMetal.colors "$data/color-schemes"
put konsole/TenshiSTEP.colorscheme "$data/konsole"
put konsole/TenshiSTEP.profile "$data/konsole"

if [ "${1:-}" = "--login" ]; then
    boot=tenshistep; [ -z "$kind" ] || boot=tenshistep-metal
    login="/usr/share/sddm/themes/TenshiSTEP$kind"; panel="/usr/share/plymouth/themes/$boot"
    sudo mkdir -p "$login" "$panel" /etc/sddm.conf.d
    sudo cp -R sddm/TenshiSTEP/. "$login/"
    [ -z "$kind" ] || sudo cp -R sddm/TenshiSTEP-Metal/. "$login/"
    sudo rm -rf /usr/share/icons/TenshiSTEP-Pointers
    sudo cp -R cursors/TenshiSTEP-Pointers /usr/share/icons/
    printf '[Theme]\nCurrent=%s\nCursorTheme=TenshiSTEP-Pointers\n' "TenshiSTEP$kind" | sudo tee /etc/sddm.conf.d/tenshistep.conf >/dev/null
    sudo cp -R plymouth/tenshistep/. "$panel/"
    [ -z "$kind" ] || { sudo cp -R plymouth/tenshistep-metal/. "$panel/"; sudo rm -f "$panel/tenshistep.plymouth"; }
    sudo plymouth-set-default-theme -R "$boot"
fi
[ "${1:-}" != "--login" ] || boot_options
echo
echo "Installed. To switch to it (your current panels are backed up, then replaced):"
echo "  ./install.sh --apply    or, in brushed steel, ./install.sh --metal"
