#!/bin/sh
# test/grub.sh OUTDIR [WIDTHxHEIGHT [DEBIAN]] - show the GRUB theme in a UEFI VM (Apple silicon or arm64 host) and
# take pictures: the menu, its last entry, the editor and the command line. Nothing is started. DEBIAN: 13 or forky.
# Sizes from 2000 high get the double-size theme, as in install.sh. METAL=1 shows the steel one.
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$1"; out=$(cd "$1" && pwd); size=${2:-1280x800}; deb=${3:-13}; high=${size#*x}
fw=${FIRMWARE:-/opt/homebrew/share/qemu/edk2-aarch64-code.fd}; k=1; from=TenshiSTEP${METAL:+-Metal}
[ "$high" -lt 2000 ] || { k=2; from=$from-2x; }
n=grub-$deb-$size${METAL:+-metal}; esp=$out/$n.esp; mkdir -p "$esp/EFI/BOOT"
docker run --rm -v "$PWD/grub/$from":/theme:ro -v "$esp/EFI/BOOT":/out -e k=$k debian:"$deb" sh -euc '
apt-get update -qq; apt-get install -y -qq --no-install-recommends grub-efi-arm64-bin grub-common fonts-urw-base35 >/dev/null 2>&1
mkdir /out/t; cp /theme/* /out/t; f=/usr/share/fonts/opentype/urw-base35/NimbusSans-Regular.otf
for px in 12 14; do grub-mkfont -n TenshiSTEP -s $((px * k)) -o /out/t/sans$px.pf2 $f >/dev/null 2>&1; done
grub-mkfont -n "TenshiSTEP Thin" -s $((3 * k)) -r 0x20-0x7e -o /out/t/thin.pf2 $f
{ for m in part_msdos fat all_video gfxterm gfxterm_background gfxmenu png; do echo "insmod $m"; done; echo "loadfont unicode"; echo "search --set=root --file /EFI/BOOT/t/theme.txt"; for p in sans12 sans14 thin; do echo "loadfont (\$root)/EFI/BOOT/t/$p.pf2"; done
echo "set gfxmode=auto
terminal_output gfxterm
background_image (\$root)/EFI/BOOT/t/backdrop.png
set theme=(\$root)/EFI/BOOT/t/theme.txt
set timeout=60
menuentry \"Debian GNU/Linux\" { true }
submenu \"Advanced options for Debian GNU/Linux\" { true }
menuentry \"Debian GNU/Linux, with Linux 6.12.117+deb13-arm64 (recovery mode)\" { true }
menuentry \"Windows Boot Manager (on /dev/nvme0n1p1)\" { true }"
for i in 1 2 3 4; do echo "menuentry \"Another system $i\" { true }"; done
echo "menuentry \"UEFI Firmware Settings\" { true }"; } >/grub.cfg
grub-mkstandalone -O arm64-efi --fonts=unicode --themes= --locales= -o /out/BOOTAA64.EFI "boot/grub/grub.cfg=/grub.cfg"'
sock=$(mktemp -d)/m
qemu-system-aarch64 -M virt -accel hvf -cpu host -m 1024 -bios "$fw" -device virtio-gpu-pci,xres="${size%x*}",yres="$high" -device qemu-xhci -device usb-kbd \
  -drive file=fat:rw:"$esp",format=raw,if=none,id=e -device virtio-blk-pci,drive=e -nic none -display none -monitor unix:"$sock",server,nowait >"$out/$n.log" 2>&1 &
p=$!
say() { printf '%s\n' "$1" | nc -w 1 -U "$sock" >/dev/null; sleep 1; }
sleep 16; say "screendump $out/$n-menu.png -f png"; say "sendkey end"; say "screendump $out/$n-end.png -f png"
say "sendkey home"; say "sendkey e"; say "screendump $out/$n-edit.png -f png"; say "sendkey esc"; say "sendkey c"; say "screendump $out/$n-command.png -f png"
kill $p; rm -rf "$esp"
