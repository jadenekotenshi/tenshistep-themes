#!/bin/bash
# Runs inside the image: one scene on Xvfb, screenshots to /out.
#   desktop  Plasma session with a file manager and the control gallery
#   menu     the same with an open menu and a front panel drawer
#   wayland  the same session under KWin's Wayland compositor, nested
#   login    the SDDM greeter in test mode
#   loginkeys  the login window's on-screen keyboard
#   drawers  drag taskbar buttons into front panel drawers, open one, take one out
#   taskbar  drag taskbar buttons to the front panel, move one, take one off, and use the button menu
#   scroll   both scrollers, left-to-right and right-to-left
#   lists    a list being edited, and one whose colours change while it runs
#   files    Dolphin with a selection, then a split view, then a rename
#   kcm_...  System Settings opened on that page
#   gtk3, gtk4  GTK's own control gallery; adw does the same for libadwaita
#   remove   install twice, remove, and list what is left (text only)
#   pointers whether every pointer name is there (text only)
#   lock     the locker in test mode: asleep, awake, wrong password, right password
#   lockkeys the on-screen keyboard: plain, Shift, Caps Lock, accents, Delete, then an unlock
#   lockreal the same through KWin on Wayland, as in a real session
#   splash   the Plasma splash screen
#   logout   the logout screen: every choice, with updates waiting, each countdown, and its keys
export LANG=C.UTF-8 HOME=/home/tenshi XDG_RUNTIME_DIR=/tmp/run DISPLAY=:7 XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 \
 XDG_SESSION_TYPE=x11 QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORMTHEME=kde XDG_MENU_PREFIX=plasma- \
 XDG_CONFIG_DIRS=/home/tenshi/.config/kdedefaults:/etc/xdg   # what startplasma does
SIZE=${SIZE:-1600x1000}; scene=$1; apply=--apply; look=org.tenshistep.desktop; shell=org.tenshistep.lockscreen; [ -z "$METAL" ] || { apply=--metal; look=org.tenshistep.metal; shell=$shell.metal; }; mkdir -p $XDG_RUNTIME_DIR; chmod 700 $XDG_RUNTIME_DIR; cd ~
wait_for() { for _ in $(seq 1 80); do eval "$1" >/dev/null 2>&1 && return 0; sleep .25; done; echo "timed out: $1"; return 1; }
shot() { import -window root /out/$1.png; }
Xvfb :7 -screen 0 ${SIZE:-1600x1000}x24 >/dev/null 2>&1 &
wait_for xdpyinfo; dbus-update-activation-environment --all
TENSHISTEP_SKIP_BUILD=1 /src/install.sh >/dev/null
if [ $scene = login ]; then
    cp -r /src/sddm/TenshiSTEP /tmp/theme; [ -z "$METAL" ] || cp /src/sddm/TenshiSTEP-Metal/* /tmp/theme; echo preview=true >>/tmp/theme/theme.conf
    sddm-greeter-qt6 --test-mode --theme /tmp/theme >/out/login.log 2>&1 & sleep 5; shot login; exit
fi
if [ $scene = dolphin ]; then   # the same window under other styles, to tell our bugs from theirs
    kwin_x11 >/dev/null 2>&1 & sleep 2
    for st in TenshiSTEP Fusion Breeze; do dolphin -style $st ~ >/dev/null 2>&1 & p=$!; wait_for 'wmctrl -l | grep -q Dolphin'; sleep 2.5; shot dolphin-$st; kill $p; wait $p 2>/dev/null; sleep .5; done; exit
fi
if [ $scene = scroll ]; then
    /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & sleep 3
    TEXT=1 /build/bin/gallery & sleep 1.5; wmctrl -r Gallery -e 0,20,40,-1,-1; wmctrl -r Gallery -N Left; sleep .3
    TEXT=1 /build/bin/gallery -reverse & sleep 2; wmctrl -r Gallery -e 0,620,40,-1,-1; sleep 1; shot scroll; exit
fi
if [ $scene = lists ]; then
    /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & sleep 3
    EDIT=1 /build/bin/gallery & sleep 1.5; wmctrl -r Gallery -e 0,20,40,-1,-1; wmctrl -r Gallery -N Left; sleep .3
    DARK=1 /build/bin/gallery & sleep 2; wmctrl -r Gallery -e 0,620,40,-1,-1; sleep 1; wmctrl -a Left; sleep .5; shot lists; exit
fi
if [ $scene = files ]; then
    /src/install.sh $apply >/dev/null 2>&1; mkdir -p ~/f; touch ~/f/{letter,notes,todo}.txt; mkdir ~/f/{Mail,Music}
    kwin_x11 >/dev/null 2>&1 & sleep 3; dolphin ~/f >/out/files.log 2>&1 & wait_for 'wmctrl -l | grep -q Dolphin'; sleep 3
    wmctrl -r Dolphin -e 0,20,40,1000,500; sleep 1; xdotool mousemove 1300 900; xdotool key ctrl+a; sleep 1; shot files1
    xdotool key Escape F3; sleep 2; xdotool key Right; sleep 1; shot files2; xdotool key F2; sleep 1.5; shot files3; exit
fi
if [[ $scene == kcm_* ]]; then
    kbuildsycoca6 >/dev/null 2>&1; /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & sleep 3
    systemsettings $scene >/out/$scene.log 2>&1 & wait_for 'wmctrl -l | grep -qi "settings"'; sleep 5
    wmctrl -r Settings -e 0,20,40,1100,720; sleep 2
    if [ $scene = kcm_landingpage ]; then   # selected text in the search field, then another scheme while it runs
        xdotool type mouse; sleep .5; xdotool key ctrl+a; sleep 1; shot kcm_search; xdotool key BackSpace; sleep 1; shot $scene
        plasma-apply-colorscheme BreezeDark >/dev/null 2>&1; sleep 2; shot kcm_dark; plasma-apply-colorscheme TenshiSTEP >/dev/null 2>&1; sleep 2; shot kcm_back; exit
    fi
    shot $scene; exit
fi
typed() { for c in $(echo "$1" | fold -w1); do [ "$c" = - ] && c=minus; xdotool key $c; sleep .05; done; }
if [[ $scene == gtk? || $scene == adw ]]; then
    kbuildsycoca6 >/dev/null 2>&1; /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & kded6 >/dev/null 2>&1 & sleep 4; cat ~/.config/gtk-3.0/settings.ini ~/.config/gtk-4.0/gtk.css
    case $scene in gtk3) p=gtk3-widget-factory;; gtk4) p=gtk4-widget-factory;; adw) p=adwaita-1-demo;; esac
    [ $scene = gtk4 ] && export GSK_RENDERER=cairo
    $p >/out/$scene.log 2>&1 & sleep 5; xdotool mousemove 1590 990; sleep 1; shot $scene
    case $scene in
    gtk3) xdotool mousemove 1368 172 click 1; sleep 1.5; shot gtk3-menu; xdotool key Escape; sleep .5;;
    gtk4) xdotool mousemove 1362 187 click 1; sleep 1.5; shot gtk4-menu; xdotool key Escape; sleep .5;;
    adw) xdotool mousemove 577 226 click 1; sleep 1.5; shot adw-menu; xdotool key Escape; sleep .5
         xdotool mousemove 419 393 click 1; sleep 1.5; shot adw-lists; xdotool mousemove 419 621 click 1; sleep 1.5; shot adw-buttons
         xdotool mousemove 419 773 click 1; sleep 1.5; shot adw-dialog;; esac
    if [ $scene != adw ]; then xdotool key ctrl+Next; sleep 1.5; shot $scene-2; xdotool key ctrl+Next; sleep 1.5; shot $scene-3; fi; exit
fi
if [ $scene = remove ]; then   # installing twice, then removing, must leave the user's own files as they were
    mkdir -p ~/.config/gtk-4.0; echo 'button { color: red; }' >~/.config/gtk-4.0/gtk.css; cp ~/.config/gtk-4.0/gtk.css /tmp/before
    /src/install.sh $apply >/dev/null 2>&1; TENSHISTEP_SKIP_BUILD=1 /src/install.sh >/dev/null; /src/install.sh $apply >/dev/null 2>&1; echo "lines of ours: $(grep -c TenshiSTEP ~/.config/gtk-4.0/gtk.css)"
    find ~/.config/systemd -type f -exec cat {} +
    /src/install.sh --remove 2>/dev/null; cmp /tmp/before ~/.config/gtk-4.0/gtk.css && echo "gtk.css restored"
    cat ~/.config/gtk-3.0/settings.ini; echo "left over:"; find ~ -iname '*tenshi*' -not -path '*/.cache/*' -not -name '*before-tenshistep*'; exit
fi
if [ $scene = pointers ]; then
    /src/install.sh $apply >/dev/null 2>&1; python3 /src/test/pointers.py; kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme; exit
fi
if [ $scene = gtk3menu ]; then
    /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & kded6 >/dev/null 2>&1 & sleep 4
    gtk3-demo-application >/out/gtk3menu.log 2>&1 & sleep 4; TEXT=1 /build/bin/gallery & sleep 2; wmctrl -r Gallery -e 0,1000,40,-1,-1; wmctrl -a "Application Class" || wmctrl -l; wmctrl -r "Application Class" -e 0,60,60,500,400; sleep 1
    xdotool key alt+p; sleep 1.5; shot gtk3menu; exit
fi
# Click keys of the on-screen keyboard, by row, first key's x and position. Places are those
# on a 1600x1000 screen, moved to where the layout puts them on this one.
IFS=x read -r W H <<<"${SIZE:-1600x1000}"; K=$((H >= 2000 ? 2 : 1))
at() { echo $((($1 + (W / K - 1600) / 2) * K)) $((($2 + (H / K - 1000) / ${3:-1}) * K)); }
tap() { xdotool mousemove $(at $*) click 1; sleep .15; }
tapped() { for c in $(echo "$1" | fold -w1); do
    for row in '0 502 `1234567890-=' '1 568 qwertyuiop[]\' "2 582 asdfghjkl;'" '3 604 zxcvbnm,./'; do set -- $row; rest=${3%%"$c"*}
        [ "$rest" != "$3" ] && tap $(($2 + 44 * ${#rest})) $((795 + 40 * $1)); done; done; }
keysbutton="963 585 2"
if [ $scene = loginkeys ]; then   # the same keyboard in the login window; the password and what would be sent are shown in clear
    cp -r /src/sddm/TenshiSTEP /tmp/theme; [ -z "$METAL" ] || cp /src/sddm/TenshiSTEP-Metal/* /tmp/theme; echo preview=true >>/tmp/theme/theme.conf
    sed -i 's/TextInput.Password/TextInput.Normal/; s/sddm.login(\(.*\)) }$/message.text = "sent " + user.text + " " + pass.text }/' /tmp/theme/Main.qml; grep -c '"sent "' /tmp/theme/Main.qml
    sddm-greeter-qt6 --test-mode --theme /tmp/theme >/out/loginkeys.log 2>&1 & sleep 4
    tap 871 585 2; sleep .5; shot loginkeys-open
    # On a small screen the panel has moved up, so find the fields by Tab from here on: password, then back to the name.
    xdotool key shift+Tab ctrl+a; sleep .3; tapped ab; tap 1097 795; tap 540 915; tapped z; tap 1097 875    # name "aZ", Return
    tapped 'x1'; tap 521 835; tapped 1; tap 521 835; sleep .4; shot loginkeys-typed; tap 1097 875; sleep .5; shot loginkeys-sent; exit
fi
if [ $scene = lockkeys ]; then   # the on-screen keyboard: every kind of key, shown in clear, then a real unlock with it
    P=~/.local/share/plasma/shells; G=$(ls /usr/lib/*/libexec/kscreenlocker_greet)
    cp -r $P/$shell $P/org.tenshistep.clear; sed -i "s/$shell/org.tenshistep.clear/" $P/org.tenshistep.clear/metadata.json
    sed -i 's/TextInput.Password/TextInput.Normal/' $P/org.tenshistep.clear/contents/lockscreen/LockScreen.qml
    xdotool mousemove $(at $keysbutton)
    PLASMA_DEFAULT_SHELL=org.tenshistep.clear $G --testing >/out/lockkeys.log 2>&1 & g=$!; sleep 4
    xdotool click 1; sleep .5; shot lockkeys-woken          # asleep: a click on the hidden button must only wake
    tap $keysbutton; sleep .5; tapped 'a1['; tap 540 915; tapped 'a1['; tap 530 875; tapped 'a1'; tap 530 875   # plain, Shift once, Caps Lock
    tap 521 835; tapped 'a1'; tap 540 915; tapped 1; tap 521 835; tap 800 955; tapped x; sleep .4; shot lockkeys-typed
    tap 1097 795; sleep .4; shot lockkeys-deleted; kill $g; wait $g 2>/dev/null
    PLASMA_DEFAULT_SHELL=$shell $G --testing >>/out/lockkeys.log 2>&1 & g=$!; sleep 4
    xdotool mousemove 300 300 mousemove 340 340 mousemove 345 345; sleep .5; tap $keysbutton; sleep .5; tapped tenshi-test; sleep .3; shot lockkeys-hidden
    tap 1097 875; sleep 3; if kill -0 $g 2>/dev/null; then echo STILL-LOCKED; else echo UNLOCKED; fi; exit
fi
if [ $scene = lock ]; then
    export PLASMA_DEFAULT_SHELL=$shell
    $(ls /usr/lib/*/libexec/kscreenlocker_greet) --testing >/out/lock.log 2>&1 & g=$!; sleep 5; shot lock-asleep
    xdotool mousemove 300 300 mousemove 340 340; sleep 1; shot lock-awake
    typed wrong; sleep .5; shot lock-typed; xdotool key Return; sleep 2.6; shot lock-wrong; sleep 4
    typed ${TEST_PASSWORD:-tenshi-test}; xdotool key Return; sleep 3
    if kill -0 $g 2>/dev/null; then echo STILL-LOCKED; shot lock-stuck; else echo UNLOCKED; fi
    # The buttons a machine without logind never shows, then the state after unlocking without a password.
    P=~/.local/share/plasma/shells; for v in buttons open; do
        cp -r $P/$shell $P/org.tenshistep.$v; sed -i "s/$shell/org.tenshistep.$v/" $P/org.tenshistep.$v/metadata.json
        q=$P/org.tenshistep.$v/contents/lockscreen/LockScreen.qml; sed -i 's/visible: root.suspendToRamSupported/visible: true/; s/visible: session.canSwitchUser/visible: true/; s/visible: switcher.hasMultipleKeyboardLayouts/visible: true/; s/property bool awake: false/property bool awake: true/' $q
        [ $v = open ] && sed -i 's/property bool open: false/property bool open: true/' $q
        PLASMA_DEFAULT_SHELL=org.tenshistep.$v $(ls /usr/lib/*/libexec/kscreenlocker_greet) --testing >/out/lock-$v.log 2>&1 & g=$!; sleep 4; shot lock-$v; kill $g; wait $g 2>/dev/null
    done; exit
fi
if [ $scene = lockreal ]; then
    kbuildsycoca6 >/dev/null 2>&1; /src/install.sh $apply >/dev/null 2>&1
    eval "$(sed -n 's/^Environment=/export /p' ~/.config/systemd/user/plasma-kwin_wayland.service.d/tenshistep-lock.conf)"
    KWIN_COMPOSE=Q kwin_wayland --x11-display :7 --width 1600 --height 1000 --socket wl-t >/out/lockreal.log 2>&1 & wait_for 'test -S $XDG_RUNTIME_DIR/wl-t'; sleep 2
    ask() { gdbus call --session --dest org.freedesktop.ScreenSaver --object-path /ScreenSaver --method org.freedesktop.ScreenSaver.$1; }
    ask GetActive; ask Lock & sleep 6; ask GetActive; pgrep -a kscreenlocker; tr '\0' '\n' </proc/$(pgrep -f kscreenlocker_greet | head -1)/environ | grep DEFAULT_SHELL
    xdotool mousemove 300 300 mousemove 340 340 mousemove 380 380; sleep 1.5; shot lockreal-awake
    typed wrong; xdotool key Return; sleep 6; echo "after a wrong password:"; ask GetActive
    tap $keysbutton; sleep 1; tapped tenshi-test; shot lockreal-keys; tap 1097 875; sleep 3; echo "after the right one, on the on-screen keyboard:"; ask GetActive; shot lockreal-after; exit
fi
if [ $scene = logout ]; then   # no logind here, so its answers are written into copies of the theme
    kbuildsycoca6 >/dev/null 2>&1; /src/install.sh $apply >/dev/null 2>&1; kwin_x11 >/dev/null 2>&1 & sleep 3; dolphin ~ >/dev/null 2>&1 & sleep 3
    P=~/.local/share/plasma/look-and-feel; G=$(ls /usr/lib/*/libexec/ksmserver-logout-greeter)
    ask() { # NAME PROMPT PENDING: open that prompt
        cp -r $P/$look $P/org.tenshistep.$1; sed -i "s/$look/org.tenshistep.$1/" $P/org.tenshistep.$1/metadata.json
        sed -i "s/\bmaysd\b/true/g; s/\bcanLogout\b/true/g; s/spdMethods\.[A-Za-z]*/true/g; s/\bsoftwareUpdatePending\b/$3/g; s/on\([A-Z][a-z]*\)Requested/&/; s/^    Component.onCompleted: {/    onLogoutRequested: console.log('ASKED logout'); onHaltRequested: console.log('ASKED halt'); onRebootRequested: console.log('ASKED reboot'); onSuspendRequested: n => console.log('ASKED suspend', n); onCancelRequested: console.log('ASKED cancel'); onHaltUpdateRequested: console.log('ASKED halt-update'); onRebootUpdateRequested: console.log('ASKED reboot-update')\n&/" $P/org.tenshistep.$1/contents/logout/Logout.qml; sed -i "s/remaining: 30/remaining: ${4:-30}/" $P/org.tenshistep.$1/contents/logout/Countdown.qml
        $G --lookandfeel org.tenshistep.$1 >>/out/logout.log 2>&1 & g=$!; sleep 1.5
        gdbus call --session --dest org.kde.LogoutPrompt --object-path /LogoutPrompt --method org.kde.LogoutPrompt.$2 >/dev/null; sleep 2; }
    end() { kill $g 2>/dev/null; wait $g 2>/dev/null; sleep .3; }
    ask all promptAll false; shot logout-all; xdotool key Left; sleep .5; shot logout-left; xdotool key Return; sleep 1; end    # reboot
    ask pending promptAll true; shot logout-updates; xdotool key alt+p; sleep 1; end                                           # suspend 2
    ask out promptLogout false; shot logout-out; xdotool key Tab; sleep 2.5; shot logout-stopped; xdotool key Escape; sleep 1; end   # cancel
    ask reboot promptReboot false; shot logout-reboot; xdotool mousemove $((${SIZE%x*} / 2)) $((${SIZE#*x} / 2)) click 1; sleep .5; xdotool mousemove 20 20 click 1; sleep 1; end    # cancel, once
    ask halt promptShutDown true 3; sleep 3; end                                                                               # halt-update, by itself
    grep -v libEGL /out/logout.log; exit
fi
if [ $scene = splash ]; then
    ksplashqml --test --window $look >/out/splash.log 2>&1 & sleep 4; shot splash; exit
fi
kwriteconfig6 --file kwinrc --group Desktops --key Number 4
kwriteconfig6 --file kwinrc --group Desktops --key Rows 2
kbuildsycoca6 >/dev/null 2>&1
/src/install.sh $apply >/out/$scene-apply0.log 2>&1
if [ $scene = wayland ]; then
    KWIN_COMPOSE=Q kwin_wayland --x11-display :7 --width 1600 --height 1000 --socket wl-t >/out/$scene-kwin.log 2>&1 & wait_for 'test -S $XDG_RUNTIME_DIR/wl-t'; sleep 1
    export WAYLAND_DISPLAY=wl-t XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland; dbus-update-activation-environment --all
    plasmashell >/out/$scene-shell.log 2>&1 & sleep 5; /src/install.sh $apply >/out/$scene-apply.log 2>&1; sleep 3
    dolphin ~ >/dev/null 2>&1 & sleep 2; /build/bin/gallery >/out/$scene-gallery.log 2>&1 & sleep 3
    shot wayland; exit
fi
kwin_x11 >/out/$scene-kwin.log 2>&1 & wait_for 'xprop -root _NET_SUPPORTING_WM_CHECK | grep -q "#"'
plasmashell >/out/$scene-shell.log 2>&1 &
wait_for 'gdbus introspect --session --dest org.kde.plasmashell --object-path /PlasmaShell'; sleep 2
/src/install.sh $apply >/out/$scene-apply.log 2>&1; sleep 4
dolphin ~ >/out/$scene-dolphin.log 2>&1 & wait_for 'wmctrl -l | grep -q Dolphin'
[ $scene = menu ] && export MENU=1
/build/bin/gallery >/out/$scene-gallery.log 2>&1 & wait_for 'wmctrl -l | grep -q Gallery'
wmctrl -r Dolphin -e 0,60,60,760,520; wmctrl -r Gallery -e 0,860,60,-1,-1; sleep .5
wmctrl -a Gallery; sleep 2
if [ $scene = taskbar ] || [ $scene = drawers ]; then
    tiles() { grep -E '^(left|right)Tiles' ~/.config/plasma-org.kde.plasma.desktop-appletsrc | tr ',' '\n' | cut -d'|' -f1,2 | tr '\n' ' '; echo; }
    drag() { # FROMX FROMY TOX TOY [NAME]: NAME takes a picture before letting go
        xdotool mousemove $1 $2 mousedown 1; sleep .2; for i in 1 2 3 4 5 6; do xdotool mousemove_relative -- 4 3; sleep .06; done; sleep .5
        for i in 1 2 3 4 5 6 7 8; do xdotool mousemove $(($1 + ($3 - $1) * i / 8)) $(($2 + ($4 - $2) * i / 8)); sleep .06; done
        sleep .4; [ -z "$5" ] || shot $5; xdotool mouseup 1; sleep 1.5; }
    kate >/dev/null 2>&1 & wait_for 'wmctrl -l | grep -q Kate'; sleep 1.5; shot taskbar; echo "before:  $(tiles)"
    if [ $scene = drawers ]; then
        tiles() { grep -E '^(left|right)Tiles' ~/.config/plasma-org.kde.plasma.desktop-appletsrc | sed 's/applications://g; s/org\.kde\.//g; s/\.desktop//g' | tr '\n' ' '; echo; }
        now() { xdotool getactivewindow getwindowname; }
        drag 440 14 600 917 drawers-drag; echo "added:   $(tiles)"          # Kate into Files, which showed no drawer
        drag 440 14 600 917; echo "again:   $(tiles)"                       # already there: nothing
        drag 60 14 600 917; echo "itself:  $(tiles)"                        # Dolphin on its own tile: nothing
        drag 60 14 666 917; echo "second:  $(tiles)"                        # Dolphin into Tools
        wmctrl -a Gallery; sleep .5; xdotool mousemove 600 917 click 1; sleep 1; shot drawers-open
        xdotool mousemove 600 888 click 1; sleep 1; echo "opened:  $(now)"
        xdotool mousemove 600 917 click 1; sleep 1; xdotool mousemove 600 888 click 3; sleep .7; shot drawers-remove
        xdotool click 3; sleep .7; shot drawers-kept; xdotool click 3; sleep .5; xdotool click 1; sleep 1.5; echo "removed: $(tiles)"; shot drawers-removed
        xdotool mousemove 666 917 click 1; sleep 1; shot drawers-tools; grep -E 'frontpanel.*(Error|undefined|null)' /out/$scene-shell.log; exit
    fi
    drag 440 14 575 950 taskbar-drag; shot taskbar-dropped; echo "added:   $(tiles)"        # Kate, left of Files
    drag 60 14 1000 950; shot taskbar-moved; echo "moved:   $(tiles)"                       # Dolphin has a tile: it moves to the right
    drag 260 14 1000 950; echo "gallery: $(tiles)"                                          # a program without a .desktop file
    drag 440 14 800 500; echo "missed:  $(tiles)"                                           # let go over the desktop: nothing
    xdotool mousemove 60 14 click 1; sleep 1; echo "active:  $(xdotool getactivewindow getwindowname)"; xdotool click 1; sleep 1; echo "then:    $(xdotool getactivewindow getwindowname)"
    xdotool click 3; sleep 1; shot taskbar-menu; xdotool key Escape; sleep .5
    xdotool mousemove 560 950; sleep .5; xdotool click 3; sleep 1; shot taskbar-remove
    xdotool mousemove 660 839 click 1; sleep 1.5; echo "removed: $(tiles)"; shot taskbar-removed
    xdotool mousemove 800 930 click 3; sleep 1; shot taskbar-nothing; xdotool key Escape; exit
fi
if [ $scene = menu ]; then shot menu; xdotool key Escape Escape; xdotool mousemove ${DRAWER:-666 917} click 1; sleep 1.5; shot drawer; else shot desktop; fi
