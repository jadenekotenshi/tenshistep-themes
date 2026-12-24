#!/usr/bin/env python3
"""Draw the mouse pointers and write them as an Xcursor theme (no xcursorgen needed).

The arrow is OPENSTEP 4.2's own, pixel for pixel. The others follow it: solid black, a
one pixel white edge, no shadow. Each is drawn once and enlarged by whole steps, so the
pixels stay square on dense screens.
"""
import colorsys, math, os, shutil, struct
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'cursors', 'TenshiSTEP-Pointers')
SIZES = {24: 1, 48: 2, 72: 3, 96: 4}     # nominal size: enlargement
INK = {'#': (0, 0, 0), 'o': (255, 255, 255), '+': (85, 85, 85), '=': (170, 170, 170)}

ARROW = '''
oo.........
o#o........
o##o.......
o###o......
o####o.....
o#####o....
o######o...
o#######o..
o########o.
o#####oooo.
o##o##o....
o#o.o##o...
oo..o##o...
.....o##o..
.....o##o..
......oo...'''
IBEAM = '''
##.##
..#..
..#..
..#..
..#..
..#..
..#..
..#..
..#..
..#..
..#..
..#..
..#..
##.##'''
HAND = '''
....##..........
...#oo#.........
...#oo#.........
...#oo#.........
...#oo###.......
...#oo#oo###....
...#oo#oo#oo##..
##.#oo#oo#oo#o#.
#o##oooooooo#o#.
#oo#oooooooooo#.
.#ooooooooooo#..
..#oooooooooo#..
..#oooooooooo#..
...#oooooooo#...
....#oooooo#....
....########....'''
OPEN = '''
......##........
...##.#oo##.....
..#oo##oo#o#....
..#oo##oo#oo##..
...#oo#oo#oo#o#.
...#oo#oo#oo#o#.
.##.#oooooooo#o#
#oo##ooooooooo#.
#ooo#ooooooooo#.
.#ooooooooooo#..
..#oooooooooo#..
..#ooooooooo#...
...#oooooooo#...
....#oooooo#....
....########....'''
CLOSED = '''
...##.##.##.....
..#oo#oo#oo##...
..#oo#oo#oo#o#..
...#oooooooo#o#.
.###ooooooooo#..
#oo#ooooooooo#..
#oooooooooooo#..
.#oooooooooo#...
..#ooooooooo#...
...#ooooooo#....
...#ooooooo#....
...#########....'''
HRES = '''
...#........#...
..##........##..
.###........###.
################
.###........###.
..##........##..
...#........#...'''
DRES = '''
######.....
####.......
#####......
#.###......
#..###.....
#...###...#
.....###..#
......###.#
......#####
.......####
.....######'''
MOVE = '''
.......#.......
......###......
.....#####.....
.......#.......
.......#.......
..#....#....#..
.##....#....##.
###############
.##....#....##.
..#....#....#..
.......#.......
.......#.......
.....#####.....
......###......
.......#.......'''
SPLITH = '''
.......##.......
.......##.......
..#....##....#..
.##....##....##.
######.##.######
.##....##....##.
..#....##....#..
.......##.......
.......##.......'''
CROSS = '''
.......#.......
.......#.......
.......#.......
.......#.......
.......#.......
.......#.......
...............
#######.#######
...............
.......#.......
.......#.......
.......#.......
.......#.......
.......#.......
.......#.......'''
CELL = '''
....###....
....#o#....
....#o#....
....#o#....
#####o#####
#ooooooooo#
#####o#####
....#o#....
....#o#....
....#o#....
....###....'''
X = '''
##.......##
###.....###
.###...###.
..###.###..
...#####...
....###....
...#####...
..###.###..
.###...###.
###.....###
##.......##'''
PENCIL = '''
..........##.
.........#oo#
........#oo##
.......#o###.
......#oo##..
.....#oo##...
....#oo##....
...#oo##.....
..#oo##......
.#o##........
.####........
###..........
#............'''
UPARROW = '''
....#....
...###...
..#####..
.#######.
#########
...###...
...###...
...###...
...###...
...###...
...###...'''
LENS = '''
...#####.......
..#=====#......
.#=======#.....
#=========#....
#=========#....
#=========#....
#=========#....
#=========#....
.#=======#.....
..#=====###....
...#####.###...
..........###..
...........###.
............##.'''
BADGE = {   # small marks set beside the arrow
 'plus':  '.###.\n.#o#.\n##o##\n#ooo#\n##o##\n.#o#.\n.###.',
 'query': '.####.\n##..##\n....##\n...##.\n..##..\n......\n..##..\n..##..',
 'link':  '...#####\n....####\n...#####\n..###.##\n.###...#\n.##.....\n.##.....',
 'menu':  '########\n#oooooo#\n#o####o#\n#oooooo#\n#o####o#\n#oooooo#\n#o####o#\n#oooooo#\n########',
}

def grid(text):
    """{(x, y): colour} of a drawing."""
    return {(x, y): INK[c] for y, row in enumerate(text.strip('\n').split('\n')) for x, c in enumerate(row) if c != '.'}
def shift(g, dx, dy): return {(x + dx, y + dy): c for (x, y), c in g.items()}
def turn(g): return {(y, x): c for (x, y), c in g.items()}
def mirror(g):
    w = max(x for x, _ in g); return {(w - x, y): c for (x, y), c in g.items()}
def upend(g):
    h = max(y for _, y in g); return {(x, h - y): c for (x, y), c in g.items()}
def edged(g):
    """The arrow's white edge: every empty pixel touching the shape sideways."""
    out = {(x + a, y + b): INK['o'] for x, y in g for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))}
    out.update(g); return out
def middle(g):
    xs = [x for x, _ in g]; ys = [y for _, y in g]
    return (min(xs) + max(xs)) // 2, (min(ys) + max(ys)) // 2
def over(*gs):
    out = {}
    for g in gs: out.update(g)
    return out

def disc(phase, r=8.0):
    """The spinning optical disc."""
    g = {}
    for y in range(16):
        for x in range(16):
            dx, dy = x - 7.5, y - 7.5; d = math.hypot(dx, dy)
            if d > r: continue
            if d > r - 1.1 or 1.4 < d < 2.4: g[x, y] = INK['#']
            elif d <= 1.4: g[x, y] = INK['o']
            else:
                t = (math.atan2(dy, dx) / (2 * math.pi) + phase) % 1
                light = .55 + .45 * abs(math.cos(2 * math.pi * t))
                g[x, y] = tuple(int(255 * v) for v in colorsys.hsv_to_rgb(int(t * 8) / 8, .62, light))
    return g
def barred():
    g = {}
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 7.5)
            if 5.2 < d <= 8 or (d <= 6 and abs(x - y) <= 1): g[x, y] = INK['#']
    return edged(g)

def write(name, frames, hot, delay=0):
    """frames: grids sharing one coordinate system; hot: the hot spot in it."""
    x0 = min(x for f in frames for x, _ in f); y0 = min(y for f in frames for _, y in f)
    x0, y0 = min(x0, hot[0]), min(y0, hot[1])
    w = max(max(x for f in frames for x, _ in f), hot[0]) - x0 + 1
    h = max(max(y for f in frames for _, y in f), hot[1]) - y0 + 1
    images = []
    for nominal, k in SIZES.items():
        for f in frames:
            rows = []
            for y in range(h):
                row = b''
                for x in range(w):
                    c = f.get((x + x0, y + y0))
                    row += struct.pack('<I', 0xff000000 | c[0] << 16 | c[1] << 8 | c[2] if c else 0) * k
                rows.append(row * k)
            # The enlarged arrow points with the middle of its enlarged tip pixel.
            hx, hy = (hot[0] - x0) * k + (k - 1) // 2, (hot[1] - y0) * k + (k - 1) // 2
            images.append((nominal, struct.pack('<9I', 36, 0xfffd0002, nominal, 1, w * k, h * k, hx, hy, delay) + b''.join(rows)))
    pos = 16 + 12 * len(images); toc = b''; body = b''
    for nominal, data in images:
        toc += struct.pack('<3I', 0xfffd0002, nominal, pos + len(body)); body += data
    with open(os.path.join(OUT, 'cursors', name), 'wb') as fh:
        fh.write(b'Xcur' + struct.pack('<3I', 16, 0x10000, len(images)) + toc + body)

ALIAS = '''
default: wayland-cursor left_ptr arrow top_left_arrow size-bdiag size-fdiag size-hor size-ver
text: xterm ibeam
pointer: hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106
openhand: grab
closedhand: grabbing dnd-move move dnd-none 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f fcf21c00b30f7e3f83fe0dfd12e71cff
wait: watch
progress: left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599
help: question_arrow whats_this left_ptr_help 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b
copy: dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8
alias: link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8
not-allowed: crossed_circle circle 03b6e0fcb3499374a867c041f52298f0
no-drop: dnd-no-drop forbidden
size_hor: ew-resize e-resize w-resize h_double_arrow sb_h_double_arrow left_side right_side
size_ver: ns-resize n-resize s-resize v_double_arrow sb_v_double_arrow top_side bottom_side 00008160000006810000408080010102
size_fdiag: nwse-resize nw-resize se-resize top_left_corner bottom_right_corner
size_bdiag: nesw-resize ne-resize sw-resize top_right_corner bottom_left_corner
col-resize: split_h
row-resize: split_v
fleur: size_all all-scroll
up-arrow: center_ptr
crosshair: cross tcross color-picker
cell: plus
x-cursor: X_cursor pirate
pencil: draft
'''
def main():
    shutil.rmtree(OUT, ignore_errors=True); os.makedirs(os.path.join(OUT, 'cursors'))
    A = grid(ARROW); tip = (1, 1)
    mid = lambda name, g: write(name, [edged(g)], middle(g))
    beside = lambda b, dx=9, dy=9: over(edged(shift(grid(BADGE[b]), dx, dy)), A)
    write('default', [A], tip)
    write('right_ptr', [mirror(A)], (max(x for x, _ in A) - 1, 1))
    mid('text', grid(IBEAM)); mid('vertical-text', turn(grid(IBEAM)))
    write('pointer', [edged(grid(HAND))], (4, 0))
    mid('openhand', grid(OPEN)); mid('closedhand', grid(CLOSED))
    discs = [disc(i / 12) for i in range(12)]
    write('wait', [edged(d) for d in discs], (8, 8), 70)
    write('progress', [over(edged(shift(d, 9, 7)), A) for d in discs], tip, 70)
    write('help', [beside('query')], tip); write('copy', [beside('plus')], tip)
    write('alias', [beside('link')], tip); write('context-menu', [beside('menu')], tip)
    write('not-allowed', [barred()], (8, 8)); write('no-drop', [barred()], (8, 8))
    mid('size_hor', grid(HRES)); mid('size_ver', turn(grid(HRES)))
    mid('size_fdiag', grid(DRES)); mid('size_bdiag', mirror(grid(DRES)))
    mid('col-resize', grid(SPLITH)); mid('row-resize', turn(grid(SPLITH)))
    mid('fleur', grid(MOVE)); mid('crosshair', grid(CROSS)); mid('cell', grid(CELL)); mid('x-cursor', grid(X))
    write('pencil', [edged(grid(PENCIL))], (0, 12))
    up = grid(UPARROW)
    write('up-arrow', [edged(up)], (4, 0)); write('down-arrow', [edged(upend(up))], (4, 10))
    write('left-arrow', [edged(turn(up))], (0, 4)); write('right-arrow', [edged(mirror(turn(up)))], (10, 4))
    bar = {(x, 5): INK['#'] for x in range(3, 8)}
    write('zoom-out', [edged(over(grid(LENS), bar))], (5, 5)); write('zoom-in', [edged(over(grid(LENS), bar, turn(bar)))], (5, 5))
    for line in ALIAS.strip().split('\n'):
        name, others = line.split(':')
        for o in others.split(): os.symlink(name, os.path.join(OUT, 'cursors', o))
    text = '[Icon Theme]\nName=TenshiSTEP Pointers\nComment=The OPENSTEP 4.2 arrow, and pointers to match\nInherits=breeze_cursors\n'
    open(os.path.join(OUT, 'index.theme'), 'w').write(text)
main()
