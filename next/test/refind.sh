#!/bin/sh
# test/refind.sh OUTDIR - boot rEFInd with the theme in a UEFI VM (Apple silicon or arm64 host) and take a picture
cd "$(dirname "$0")/.." || exit 1
out=$1; esp=$out/esp; fw=${FIRMWARE:-/opt/homebrew/share/qemu/edk2-aarch64-code.fd}
rm -rf "$esp"; mkdir -p "$esp/EFI/BOOT/themes" "$esp/EFI/debian" "$esp/EFI/Microsoft/Boot"
docker run --rm -v "$out":/out tenshistep-test cp /opt/refind/usr/share/refind/refind/refind_aa64.efi /out/refind.efi
cp "$out/refind.efi" "$esp/EFI/BOOT/BOOTAA64.EFI"
cp "$out/refind.efi" "$esp/EFI/debian/grubaa64.efi"; cp "$out/refind.efi" "$esp/EFI/Microsoft/Boot/bootmgfw.efi"
cp -R refind/TenshiSTEP "$esp/EFI/BOOT/themes/"
printf 'timeout 0\nresolution 1280 800\nuse_nvram false\ninclude themes/TenshiSTEP/theme.conf\n' > "$esp/EFI/BOOT/refind.conf"
rm -f "$out/rmon"
qemu-system-aarch64 -M virt -accel hvf -cpu host -m 512 -bios "$fw" -device virtio-gpu-pci,xres=1280,yres=800 -device qemu-xhci -device usb-kbd \
  -drive file=fat:rw:"$esp",format=raw,if=none,id=e -device virtio-blk-pci,drive=e -nic none -display none -monitor unix:"$out/rmon",server,nowait >"$out/refind.log" 2>&1 &
p=$!; sleep 9
printf 'screendump %s/refind.ppm\n' "$out" | nc -w 1 -U "$out/rmon" >/dev/null; sleep 1; kill $p
magick "$out/refind.ppm" "$out/refind.png"; rm -rf "$esp" "$out/refind.ppm"
