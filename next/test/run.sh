#!/bin/sh
# test/run.sh OUTDIR [scene...]  - with METAL=1 in brushed steel - render scenes in parallel; screenshots land in OUTDIR
cd "$(dirname "$0")/.." || exit 1
out=$1; shift; mkdir -p "$out"; [ $# -gt 0 ] || set -- desktop menu wayland login splash
for s in "$@"; do
    docker run --rm --shm-size=512m -e SIZE -e DRAWER -e METAL -v "$PWD":/src:ro -v tenshistep-build:/build:ro -v "$out":/out tenshistep-test sh -c '
cp /build/bin/tenshistep*.so /usr/lib/*/qt6/plugins/styles/; cp /build/bin/org.kde.kdecoration3/*.so /usr/lib/*/qt6/plugins/org.kde.kdecoration3/
cp /src/style/*.themerc /usr/share/kstyle/themes/; mkdir -p /usr/share/tenshistep; cp /src/style/data/*.colors /usr/share/tenshistep/; setcap -r /usr/bin/kwin_wayland 2>/dev/null; mkdir -p /home/tenshi; chown -R tenshi /home/tenshi
exec setpriv --reuid tenshi --regid tenshi --clear-groups timeout 75 dbus-run-session bash /src/test/session.sh '"$s" >"$out/$s-run.log" 2>&1 &
done
wait
