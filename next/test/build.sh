#!/bin/sh
# The login window and the lock screen each need their own copy of these; keep them the same.
for f in Face Field Glyph Keyboard PanelButton QtKeyboardOff; do
    cmp "$(dirname "$0")/../sddm/TenshiSTEP/$f.qml" "$(dirname "$0")/../lockscreen/org.tenshistep.lockscreen/contents/lockscreen/$f.qml" || exit 1
done
# Compile inside the Debian 13 image; the result stays in a Docker volume.
cd "$(dirname "$0")/.." || exit 1
exec docker run --rm -v "$PWD":/src:ro -v tenshistep-build:/build tenshistep-test sh -c '
cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DTENSHISTEP_GALLERY=ON >/build/c.log 2>&1 || { tail -30 /build/c.log; exit 1; }
ninja -C /build'
