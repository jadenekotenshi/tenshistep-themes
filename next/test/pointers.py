"""Inside the image: does libXcursor find every pointer name Breeze has, in our theme?"""
import ctypes, os, sys
x = ctypes.CDLL('libXcursor.so.1')
class Image(ctypes.Structure): _fields_ = [(n, ctypes.c_uint32) for n in 'version size width height xhot yhot delay'.split()] + [('pixels', ctypes.POINTER(ctypes.c_uint32))]
class Images(ctypes.Structure): _fields_ = [('n', ctypes.c_int), ('images', ctypes.POINTER(ctypes.POINTER(Image))), ('name', ctypes.c_char_p)]
x.XcursorLibraryLoadImages.restype = ctypes.POINTER(Images)
ours = os.path.expanduser('~/.local/share/icons/TenshiSTEP-Pointers/cursors'); missing = []
for n in sorted(os.listdir('/usr/share/icons/breeze_cursors/cursors')):
    if not os.path.exists(f'{ours}/{n}'): missing.append(n)
for size in (24, 36, 48, 96):
    i = x.XcursorLibraryLoadImages(b'left_ptr', b'TenshiSTEP-Pointers', size)[0].images[0][0]
    print('left_ptr at', size, '->', i.width, 'x', i.height, 'hot', i.xhot, i.yhot)
print('frames in wait:', x.XcursorLibraryLoadImages(b'watch', b'TenshiSTEP-Pointers', 24)[0].n)
print('Breeze names we lack:', missing or 'none')
