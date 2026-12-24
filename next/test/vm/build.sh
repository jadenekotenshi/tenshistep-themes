#!/bin/sh
# test/vm/build.sh DIR [arm64|amd64] - make a throwaway Debian 13 Plasma machine in DIR.
# Debian's own packages, recommended ones included, as the installer would leave them; the theme
# is not in it. Boots with rEFInd. User tenshi, password tenshi-test; SSH with DIR/key.
# A foreign architecture is unpacked by the native container; its programs run through binfmt.
set -eu
dir=$(cd "$1" && pwd); arch=${2:-arm64}
case $arch in arm64) efi=aa64;; amd64) efi=x64;; *) echo "arm64 or amd64"; exit 1;; esac
echo "$arch" >"$dir/arch"
[ -f "$dir/key" ] || ssh-keygen -q -t ed25519 -N '' -C tenshistep-vm -f "$dir/key"
docker run --rm --privileged -e arch="$arch" -e efi="$efi" -v "$dir":/out -v /dev:/dev --platform "linux/$(uname -m)" debian:13 sh -euc '
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq; apt-get install -y -qq --no-install-recommends mmdebstrap fdisk dosfstools e2fsprogs qemu-utils >/dev/null
truncate -s 24G /disk.raw
printf "label: gpt\nsize=512M, type=U\ntype=L\n" | sfdisk -q /disk.raw
esp=$(losetup -f --show -o 1MiB --sizelimit 512MiB /disk.raw); root=$(losetup -f --show -o 513MiB --sizelimit $((24*1024-514))MiB /disk.raw)
trap "umount -R /mnt 2>/dev/null || true; losetup -d $esp $root" EXIT
mkfs.vfat -F32 -n ESP $esp >/dev/null; mkfs.ext4 -q -L root $root; mount $root /mnt; mkdir -p /mnt/boot/efi; mount $esp /mnt/boot/efi
mmdebstrap --quiet --variant=important --aptopt="APT::Install-Recommends true" --architectures=$arch --skip=check/empty,check/qemu \
  --include=linux-image-$arch,initramfs-tools,systemd-sysv,kde-plasma-desktop,sddm,plymouth,plymouth-themes,refind,openssh-server,sudo,network-manager,plasma-nm,gtk-3-examples,gtk-4-examples,ca-certificates,xserver-xorg,kwin-x11,fonts-dejavu-core \
  trixie /mnt http://deb.debian.org/debian
mount -t proc proc /mnt/proc   # Rosetta needs it
R=$(blkid -s UUID -o value $root); E=$(blkid -s UUID -o value $esp)
printf "UUID=$R / ext4 defaults 0 1\nUUID=$E /boot/efi vfat umask=0077 0 1\n" >/mnt/etc/fstab
echo LANG=C.UTF-8 >/mnt/etc/default/locale; echo tenshi-vm >/mnt/etc/hostname; echo "127.0.1.1 tenshi-vm" >>/mnt/etc/hosts
printf "\"Boot Debian\" \"root=UUID=$R ro quiet splash plymouth.ignore-serial-consoles\"\n" >/mnt/boot/refind_linux.conf
rm -rf /mnt/boot/efi/EFI/BOOT   # where the package puts it when there is no UEFI to ask
mkdir -p /mnt/boot/efi/EFI/refind; s=/mnt/usr/share/refind/refind
cp $s/refind_$efi.efi /mnt/boot/efi/EFI/refind/; cp -r $s/drivers_$efi $s/icons /mnt/boot/efi/EFI/refind/
printf "timeout 6\nresolution 1600 1000\nuse_nvram false\n" >/mnt/boot/efi/EFI/refind/refind.conf
printf "%s\\n" "\\EFI\\refind\\refind_$efi.efi" >/mnt/boot/efi/startup.nsh
chroot /mnt useradd -m -s /bin/bash -G sudo,video,audio,netdev tenshi; echo tenshi:tenshi-test | chroot /mnt chpasswd
echo "tenshi ALL=(ALL) NOPASSWD: ALL" >/mnt/etc/sudoers.d/tenshi; chmod 440 /mnt/etc/sudoers.d/tenshi
mkdir -p /mnt/home/tenshi/.ssh; cp /out/key.pub /mnt/home/tenshi/.ssh/authorized_keys; chroot /mnt chown -R tenshi:tenshi /home/tenshi/.ssh; chmod 700 /mnt/home/tenshi/.ssh
chroot /mnt systemctl set-default graphical.target; rm -f /mnt/etc/resolv.conf; echo "nameserver 10.0.2.3" >/mnt/etc/resolv.conf
umount -R /mnt; e2fsck -fp $root >/dev/null; qemu-img convert -O qcow2 /disk.raw /out/debian.qcow2; ls -lh /out/debian.qcow2'
