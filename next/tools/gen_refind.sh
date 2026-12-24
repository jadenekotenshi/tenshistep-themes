#!/bin/sh
# Build the rEFInd theme and firmware splash images from art/ (needs ImageMagick).
set -e
cd "$(dirname "$0")/.."
src=../tenshistep-refind/TenshiSTEP/icons; out=refind/TenshiSTEP
mkdir -p $out/icons firmware
raised() { # size fill
    e=$(($1 - 1)); i=$(($1 - 2))
    echo "-size $1x$1 xc:$2 -fill white -draw 'line 0,0 $e,0' -draw 'line 0,0 0,$e' -fill black -draw 'line 0,$e $e,$e' -draw 'line $e,0 $e,$e' -fill #555555 -draw 'line 1,$i $i,$i' -draw 'line $i,1 $i,$i'"
}
eval magick $(raised 128 '#aaaaaa' | sed "s/#/\\\\#/g") PNG24:/tmp/tile$$.png
eval magick $(raised 48 '#aaaaaa' | sed "s/#/\\\\#/g") PNG24:/tmp/small$$.png
for f in $src/*.png; do
    n=$(basename "$f")
    case $n in
    func_*|tool_*) magick /tmp/small$$.png \( "$f" -modulate 100,0 -resize 34x34 \) -gravity center -composite PNG32:$out/icons/$n ;;
    vol_*) magick "$f" -resize 48x48 PNG32:$out/icons/$n ;;
    *) magick /tmp/tile$$.png \( "$f" -modulate 100,75 -resize 96x96 \) -gravity center -composite PNG32:$out/icons/$n ;;
    esac
done
# Tools and functions the first icon set never covered, drawn from the desktop icons.
apps=icons/TenshiSTEP/apps/scalable; places=icons/TenshiSTEP/places/scalable
glyph() { rsvg-convert -w 36 -h 36 "$1" -o /tmp/g$$.png; shift
    for n in "$@"; do magick /tmp/small$$.png /tmp/g$$.png -gravity center -composite PNG32:$out/icons/$n.png; done; }
glyph $apps/utilities-terminal.svg tool_shell
glyph $apps/utilities-system-monitor.svg tool_memtest tool_fwupdate
glyph $apps/preferences-system.svg func_bootorder tool_mok_tool func_csr_rotate
glyph $apps/web-browser.svg tool_netboot
glyph $apps/accessories-calculator.svg tool_part
glyph $apps/preferences-desktop-display.svg tool_rescue tool_apple_rescue tool_windows_rescue
glyph $places/user-trash.svg func_hidden
glyph $places/folder.svg func_install
cp $out/icons/os_win.png $out/icons/os_win8.png; cp $out/icons/os_win.png $out/icons/boot_win.png; cp $out/icons/os_linux.png $out/icons/boot_linux.png
cp $out/icons/vol_internal.png $out/icons/vol_efi.png; cp $out/icons/vol_external.png $out/icons/vol_net.png
for d in left right; do
    [ $d = left ] && poly='15,2 15,29 2,15' || poly='16,2 16,29 29,15'
    magick -size 32x32 xc:none -fill white -stroke black -draw "polygon $poly" PNG32:$out/icons/arrow_$d.png
done
magick -size 24x24 xc:none -fill black -stroke white -draw 'polygon 1,1 1,17 5,13 8,20 11,19 8,12 14,12' PNG32:$out/icons/mouse.png
rm -f /tmp/g$$.png /tmp/tile$$.png /tmp/small$$.png
# Selection shows as a white ring around the tile.
magick -size 144x144 xc:none -fill black -draw 'rectangle 3,3 140,140' -fill white -draw 'rectangle 4,4 139,139' PNG32:$out/selection_big.png
magick -size 64x64 xc:none -fill black -draw 'rectangle 3,3 60,60' -fill white -draw 'rectangle 4,4 59,59' PNG32:$out/selection_small.png
# rEFInd paints the screen with the banner's first pixel, so keep a backdrop border.
magick art/panel@1x.png -bordercolor '#555577' -border 4 PNG24:$out/banner.png
cat > $out/theme.conf <<'CONF'
# TenshiSTEP for rEFInd. In refind.conf: include themes/TenshiSTEP/theme.conf
banner          themes/TenshiSTEP/banner.png
banner_scale    noscale
icons_dir       themes/TenshiSTEP/icons
selection_big   themes/TenshiSTEP/selection_big.png
selection_small themes/TenshiSTEP/selection_small.png
big_icon_size   128
small_icon_size 48
hideui          hints,arrows,badges
CONF
# Firmware logo tools take uncompressed 24-bit BMP.
for f in art/splash/*.png; do magick "$f" -alpha off -type TrueColor BMP3:firmware/$(basename "${f%.png}").bmp; done
