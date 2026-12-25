"""Brushed steel for TenshiSTEP Metal: one grain, tinted for each surface. Imported by the other generators."""
import os, random, struct, zlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STEEL, LIGHT, DARK, TITLE, TROUGH = (176, 179, 184), (233, 235, 238), (85, 87, 92), (57, 59, 64), (128, 130, 135)
LIST = (166, 169, 173)          # lists stay smooth, a shade under the metal
hexa = lambda c: '#%02x%02x%02x' % c

def png(path, w, h, kind, rows, palette=None):
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', w, h, 8, kind, 0, 0, 0))
    if palette: data += chunk(b'PLTE', b''.join(bytes(c) for c in palette))
    data += chunk(b'IDAT', zlib.compress(b''.join(b'\0' + bytes(r) for r in rows), 9)) + chunk(b'IEND', b'')
    if path:
        os.makedirs(os.path.dirname(path), exist_ok=True); open(path, 'wb').write(data)
    return data

def grain(w, h, strength=6.5, seed=7):
    """Noise smeared sideways. It wraps round, so it tiles; values are brightness steps around 0."""
    rng = random.Random(seed); rows = []
    def smear(row, n):
        for _ in range(2):                  # twice, so that streaks fade in and out
            total = sum(row[:n]); out = []
            for i in range(w): out.append(total); total += row[(i + n) % w] - row[i]
            row = out
        dev = (2 * n ** 3 / 3) ** .5        # spread of that sum
        return [v / dev for v in row]
    for _ in range(h):
        parts = [(k, smear([rng.gauss(0, 1) for _ in range(w)], n)) for k, n in ((.8, w // 5), (.5, w // 18), (.3, 6))]
        rows.append([2 * round(strength * sum(k * p[i] for k, p in parts) / 2) for i in range(w)])
    return rows
BIG, SMALL = grain(512, 256), grain(256, 64, seed=8)

def steel(path, base, g=BIG):
    soft = max(.6, min(1, base[1] / STEEL[1]))      # dark metal shows less of it
    steps = sorted({v for r in g for v in r}); at = {v: i for i, v in enumerate(steps)}
    colours = [tuple(max(0, min(255, round(c + v * soft))) for c in base) for v in steps]
    return png(path, len(g[0]), len(g), 3, [[at[v] for v in r] for r in g], colours)

def tile(path, n=60):
    """The Dock tile's diagonal shade (tile.svg), brushed."""
    a, b = (176, 176, 191), (88, 88, 105); rows = []
    for y in range(n):
        row = []
        for x in range(n):
            t = (x + y + 1) / (2 * n); v = BIG[y][x] * (1 - t * .4)
            row += [max(0, min(255, round(p + (q - p) * t + v))) for p, q in zip(a, b)]
        rows.append(row)
    return png(path, n, n, 2, rows)

if __name__ == '__main__':
    png(os.path.join(ROOT, 'art/grain.png'), 512, 256, 0, [[max(0, min(255, 128 + v)) for v in r] for r in BIG])
    T = os.path.join(ROOT, 'plasma/desktoptheme/TenshiSTEP-Metal')
    steel(T + '/steel.png', STEEL); steel(T + '/steel-light.png', LIGHT); tile(T + '/tile.png')
    tile(os.path.join(ROOT, 'art/tile.png'))
    lock = 'lockscreen/org.tenshistep.lockscreen.metal/contents/lockscreen'
    for d in ('sddm/TenshiSTEP-Metal', lock, 'plasma/look-and-feel/org.tenshistep.metal/contents/logout'):
        steel(os.path.join(ROOT, d, 'steel.png'), STEEL); steel(os.path.join(ROOT, d, 'steel-light.png'), LIGHT)
    tile(os.path.join(ROOT, lock, 'tile.png'), 124)
