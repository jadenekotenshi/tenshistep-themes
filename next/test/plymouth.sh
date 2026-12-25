#!/bin/sh
# test/plymouth.sh OUTDIR - run plymouthd with its X11 renderer and take pictures of boot and passphrase prompt; METAL=1 for the steel one
cd "$(dirname "$0")/.." || exit 1
docker run --rm --privileged -t -e METAL -v "$PWD":/src:ro -v "$1":/out tenshistep-test bash -c '
mkdir -p /etc/plymouth; t=tenshistep; D=/usr/share/plymouth/themes; cp -r /src/plymouth/tenshistep $D/; [ -z "$METAL" ] || { t=tenshistep-metal; cp -r $D/tenshistep $D/$t; cp /src/plymouth/$t/* $D/$t/; rm $D/$t/tenshistep.plymouth; }
printf "[Daemon]\nTheme=$t\nShowDelay=0\n" >/etc/plymouth/plymouthd.conf
export DISPLAY=:7; Xvfb :7 -screen 0 1600x1000x24 >/dev/null 2>&1 & sleep 1.5
plymouthd --mode=boot --kernel-command-line="splash" --graphical-boot --ignore-serial-consoles --no-boot-log; plymouth show-splash; sleep 3
import -window root /out/plymouth.png
plymouth ask-for-password --prompt="Disk passphrase" & sleep 2; import -window root /out/plymouth-pass.png; plymouth quit'
