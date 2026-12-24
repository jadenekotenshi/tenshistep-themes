#!/usr/bin/env python3
"""Draw the TenshiSTEP artwork: cube, login/boot panel, icons, splash images.

Needs rsvg-convert. Geometry and greys of the panel follow the OPENSTEP 4.2
login window (462x260, 3 px bevel, radial grey) measured from a running system.
"""
import json, os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, 'art')
BACK = '#555577'
W, H = 462, 260
wm = json.load(open(os.path.join(ART, 'wordmark.json')))

def svg(w, h, body, defs=''):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">'
            f'<defs>{defs}</defs>{body}</svg>')

def out(name, text):
    path = os.path.join(ART, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'w').write(text)
    return path

def png(src, dst, w=None, h=None):
    dst = os.path.join(ART, dst)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    cmd = ['rsvg-convert', src, '-o', dst]
    if w: cmd += ['-w', str(w)]
    if h: cmd += ['-h', str(h)]
    subprocess.check_call(cmd)

def wordmark(cx, top, cap):
    s = cap / wm['cap']; x = cx - wm['width'] * s / 2; y = top + cap
    g = lambda dx, dy, c: f'<path transform="translate({x+dx:.2f} {y+dy:.2f}) scale({s:.5f})" fill="{c}" d="{wm["path"]}"/>'
    return g(-1.1, -1.1, '#f0f0f0') + g(1.2, 1.3, '#1c1c1c') + g(0, 0, '#686869')

# The angel, drawn in a 100x100 square and projected on the cube's top face.
ANGEL = ('<g stroke-linejoin="round" stroke-linecap="round">'
  '<path d="M46 42 C34 22 14 22 8 40 C16 38 18 42 14 50 C22 47 26 50 24 58 C32 53 40 52 46 54 Z" fill="#ff4fd8"/>'
  '<path d="M54 42 C66 22 86 22 92 40 C84 38 82 42 86 50 C78 47 74 50 76 58 C68 53 60 52 54 54 Z" fill="#35d6ff"/>'
  '<path d="M50 40 L70 90 Q50 97 30 90 Z" fill="#ffffff"/>'
  '<circle cx="50" cy="31" r="9.5" fill="#ffffff"/>'
  '<ellipse cx="50" cy="13" rx="17" ry="5.5" fill="none" stroke="#ffd91a" stroke-width="5"/></g>')

def cube(x, y, s):
    """Tilted black cube inside an s-wide square at x,y."""
    k = s / 100
    A, B, C, D = (18, 28), (64, 6), (90, 54), (43, 78)      # top face
    e = (-5, 19)                                            # depth
    P = lambda *q: ' '.join(f'{a:.1f},{b:.1f}' for a, b in q)
    d = lambda q: (q[0] + e[0], q[1] + e[1])
    m = f'matrix({(B[0]-A[0])/100} {(B[1]-A[1])/100} {(D[0]-A[0])/100} {(D[1]-A[1])/100} {A[0]} {A[1]})'
    return (f'<g transform="translate({x} {y}) scale({k})">'
        f'<polygon points="{P((24,36),(70,16),(97,62),(88,84),(44,104),(20,60))}" fill="#000" opacity=".28"/>'
        f'<polygon points="{P(A, D, d(D), d(A))}" fill="url(#side)"/>'
        f'<polygon points="{P(D, C, d(C), d(D))}" fill="url(#foot)"/>'
        f'<polygon points="{P(A, B, C, D)}" fill="#050505"/>'
        f'<path d="M{A[0]} {A[1]} L{B[0]} {B[1]}" stroke="#e8e8e8" stroke-width="1.6"/>'
        f'<path d="M{A[0]} {A[1]} L{D[0]} {D[1]} L{C[0]} {C[1]}" stroke="#777" stroke-width="1" fill="none"/>'
        f'<path d="M{A[0]} {A[1]} L{d(A)[0]} {d(A)[1]}" stroke="#ddd" stroke-width="1.4"/>'
        f'<g transform="{m} translate(7 7) scale(.86)">{ANGEL}</g></g>')

DEFS = ('<linearGradient id="side" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6a6a6a"/><stop offset="1" stop-color="#0c0c0c"/></linearGradient>'
        '<linearGradient id="foot" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#111"/><stop offset="1" stop-color="#555"/></linearGradient>'
        '<radialGradient id="face" gradientUnits="userSpaceOnUse" cx="231" cy="78" r="300" gradientTransform="translate(0 0)">'
        '<stop offset="0" stop-color="#9b9ba1"/><stop offset=".45" stop-color="#8a8b8d"/><stop offset="1" stop-color="#7a7a7a"/></radialGradient>')

def rule(y):
    return f'<rect x="3" y="{y}" width="{W-7}" height="1" fill="#292929"/><rect x="3" y="{y+1}" width="{W-7}" height="1" fill="#d5d5d5"/>'

def panel(rules=True, mark=True, cube_at=(198, 176, 66)):
    b = f'<rect width="{W}" height="{H}" fill="url(#face)"/>'
    b += f'<polygon points="0,0 {W},0 {W-4},3 3,3 3,{H-4} 0,{H}" fill="#e4e4ee"/>'
    b += f'<polygon points="{W},0 {W},{H} 0,{H} 4,{H-4} {W-4},{H-4} {W-4},4" fill="#2a2a2c"/>'
    b += f'<path d="M{W-1} 1 V{H-1} H1" stroke="#0a0a0b" stroke-width="2" fill="none"/>'
    if rules: b += rule(88) + rule(169)
    if mark: b += wordmark(W / 2, 19, 46)
    if cube_at: b += cube(*cube_at)
    return b

# ---- 48 px application icons, light from the upper left -------------------
def page(x, y, w, h, extra=''):
    return (f'<path d="M{x+2} {y+2} h{w} v{h} h-{w} z" fill="#000" opacity=".35"/>'
            f'<path d="M{x} {y} h{w-8} l8 8 v{h-8} h-{w} z" fill="#fff" stroke="#000"/>'
            f'<path d="M{x+w-8} {y} v8 h8 z" fill="#aaa" stroke="#000"/>{extra}')
lines = lambda x, y, n, w, c='#555': ''.join(f'<rect x="{x}" y="{y+4*i}" width="{w - (i % 3) * 4}" height="1.4" fill="{c}"/>' for i in range(n))
FOLDER = ('<path d="M7 15 h34 v28 h-34 z" transform="translate(2 2)" opacity=".35"/>'
          '<path d="M5 12 l3 -4 h12 l3 4 h18 v28 h-36 z" fill="#c9c2a8" stroke="#000"/>'
          '<path d="M5.8 39 V13 H40" stroke="#fff" fill="none"/><path d="M6 39.2 H40.2 V13" stroke="#847c60" fill="none"/>')
SCREEN = lambda inner: ('<path d="M6 8 h38 v30 h-38 z" opacity=".35"/><rect x="4" y="5" width="38" height="31" fill="#aaa" stroke="#000"/>'
          '<path d="M5 35 V6 H41" stroke="#fff" fill="none"/><path d="M5.5 35.3 H41.3 V6.5" stroke="#555" fill="none"/>'
          f'<rect x="8" y="9" width="30" height="22" fill="#000"/>{inner}<path d="M15 36.5 h16 l4 7 h-24 z" fill="#888" stroke="#000"/>')
ICONS = {
 'system-file-manager': FOLDER + '<path d="M13 32 V24 L23 17 L33 24 V32 z" fill="#fff" stroke="#000"/><rect x="20.5" y="25" width="5" height="7" fill="#555"/>',
 'folder': FOLDER,
 'utilities-terminal': SCREEN('<path d="M12 14 l5 4 -5 4" stroke="#fff" stroke-width="2" fill="none"/><rect x="19" y="22" width="8" height="2" fill="#fff"/>'),
 'accessories-text-editor': page(8, 4, 28, 38, lines(12, 14, 6, 19)) + '<path d="M22 34 L39 12 l5 4 L27 38 l-7 3 z" fill="#d8b23c" stroke="#000"/><path d="M39 12 l3 -4 5 4 -3 4 z" fill="#c55" stroke="#000"/><path d="M20 41 l2 -7 5 4 z" fill="#eee" stroke="#000"/>',
 'internet-mail': '<path d="M5 14 h38 v26 h-38 z" transform="translate(2 2)" opacity=".35"/><rect x="4" y="11" width="39" height="27" fill="#f2f2f2" stroke="#000"/><path d="M4 11 L23.5 27 43 11 M4 38 L18 23 M43 38 L29 23" stroke="#555" fill="none"/><rect x="33" y="13" width="8" height="9" fill="#7a4fb0" stroke="#000"/>',
 'web-browser': '<circle cx="26" cy="27" r="19" opacity=".35"/><circle cx="24" cy="24" r="19" fill="#4a6fae" stroke="#000"/><path d="M12 12 q8 -5 13 -1 l-2 6 -7 3 -3 6 -7 -4 q1 -6 6 -10 z M24 25 l9 1 4 5 -5 9 -6 2 -3 -8 z M32 9 l8 6 2 8 -6 -1 -5 -6 z" fill="#7faa5a" stroke="#233" stroke-width=".7"/><path d="M9 20 A16 16 0 0 1 24 7" stroke="#fff" stroke-width="1.6" fill="none" opacity=".8"/>',
 'preferences-system': '<rect x="7" y="7" width="38" height="38" opacity=".35"/><rect x="4" y="4" width="38" height="38" fill="#aaa" stroke="#000"/><path d="M5 41 V5 H41" stroke="#fff" fill="none"/>' + ''.join(f'<rect x="{11+11*i}" y="9" width="3" height="28" fill="#555"/><rect x="{7+11*i}" y="{y}" width="11" height="7" fill="#ddd" stroke="#000"/>' for i, y in enumerate((14, 25, 11))),
 'user-trash': '<ellipse cx="26" cy="41" rx="15" ry="4" opacity=".35"/><path d="M10 13 L13 41 Q24 46 35 41 L38 13 z" fill="#9a9a9a" stroke="#000"/>' + ''.join(f'<path d="M{16+5*i} 17 L{17.6+4.2*i} 41" stroke="#555" stroke-width="1.6"/>' for i in range(4)) + '<ellipse cx="24" cy="12" rx="15" ry="4.5" fill="#d4d4d4" stroke="#000"/><ellipse cx="24" cy="12.5" rx="10" ry="2.4" fill="#444"/>',
 'accessories-calculator': '<rect x="11" y="6" width="30" height="40" opacity=".35"/><rect x="8" y="3" width="30" height="40" fill="#888" stroke="#000"/><path d="M9 42 V4 H37" stroke="#fff" fill="none"/><rect x="12" y="8" width="22" height="7" fill="#c8d4b8" stroke="#000"/>' + ''.join(f'<rect x="{12+6*c}" y="{19+6*r}" width="4" height="4" fill="{"#d0803c" if c==3 else "#eee"}" stroke="#000" stroke-width=".7"/>' for c in range(4) for r in range(4)),
 'preferences-desktop-display': SCREEN('<rect x="8" y="9" width="30" height="22" fill="#555577"/><rect x="13" y="13" width="14" height="10" fill="#aaa" stroke="#000"/><rect x="13" y="13" width="14" height="3"/>'),
 'utilities-system-monitor': SCREEN('<path d="M9 26 l5 -3 4 4 5 -12 4 9 4 -4 6 5" stroke="#6f6" stroke-width="1.6" fill="none"/>'),
 'preferences-system-windows': '<g><rect x="16" y="15" width="28" height="26" opacity=".35"/><rect x="4" y="5" width="26" height="22" fill="#aaa" stroke="#000"/><rect x="4" y="5" width="26" height="5" fill="#555"/><rect x="13" y="12" width="28" height="26" fill="#fff" stroke="#000"/><rect x="13" y="12" width="28" height="6"/><rect x="13.5" y="34" width="27" height="3.5" fill="#aaa"/></g>',
}
ALIAS = {
 'system-file-manager': ['org.kde.dolphin', 'user-home'],
 'utilities-terminal': ['org.kde.konsole', 'konsole'],
 'accessories-text-editor': ['org.kde.kate', 'kate', 'org.kde.kwrite', 'kwrite', 'text-editor'],
 'internet-mail': ['kmail', 'org.kde.kmail2', 'thunderbird', 'mail-client'],
 'web-browser': ['internet-web-browser', 'applications-internet', 'org.kde.falkon', 'konqueror', 'org.kde.konqueror'],
 'preferences-system': ['systemsettings', 'org.kde.systemsettings'],
 'user-trash': ['user-trash-full', 'trash-empty'],
 'accessories-calculator': ['kcalc', 'org.kde.kcalc'],
 'utilities-system-monitor': ['org.kde.plasma-systemmonitor', 'ksysguard'],
 'folder': ['inode-directory', 'folder-documents', 'folder-download', 'folder-music', 'folder-pictures', 'folder-videos', 'folder-open'],
}

def main():
    cube_svg = out('cube.svg', svg(100, 104, cube(0, 0, 100), DEFS))
    full = out('panel.svg', svg(W, H, panel(), DEFS))                      # splash and boot
    login = out('panel-login.svg', svg(W, H, panel(), DEFS))               # login adds its fields live
    for s in (1, 2): png(full, f'panel@{s}x.png', W * s)
    png(cube_svg, 'cube.png', 256)
    # Firmware splash: panel centred on the backdrop. BMP is what firmware tools take.
    for w, h in ((1024, 768), (1920, 1080), (2560, 1440), (3840, 2160)):
        k = 2 if h >= 2000 else 1
        g = f'<rect width="{w}" height="{h}" fill="{BACK}"/><g transform="translate({(w-W*k)//2} {(h-H*k)//2}) scale({k})">{panel()}</g>'
        p = out(f'splash/splash-{w}x{h}.svg', svg(w, h, g, DEFS))
        png(p, f'splash/splash-{w}x{h}.png')
        os.remove(p)
    # Icon theme: generic names first, aliases as links
    base = os.path.join(ROOT, 'icons', 'TenshiSTEP')
    apps = os.path.join(base, 'apps', 'scalable'); places = os.path.join(base, 'places', 'scalable')
    for d in (apps, places): os.makedirs(d, exist_ok=True)
    for name, body in ICONS.items():
        d = places if name in ('folder', 'user-trash') else apps
        open(os.path.join(d, name + '.svg'), 'w').write(svg(48, 48, body))
        for a in ALIAS.get(name, []):
            dd = places if a in ('user-home', 'user-trash-full') else d
            link = os.path.join(dd, a + '.svg')
            if os.path.lexists(link): os.remove(link)
            os.symlink(os.path.relpath(os.path.join(d, name + '.svg'), dd), link)
    for n in ('tenshistep', 'start-here-kde', 'start-here'):
        dd = apps if n == 'tenshistep' else places
        open(os.path.join(dd, n + '.svg'), 'w').write(svg(100, 104, cube(0, 0, 100), DEFS))
    open(os.path.join(base, 'index.theme'), 'w').write(
        '[Icon Theme]\nName=TenshiSTEP\nComment=OPENSTEP style icons\nInherits=breeze,hicolor\nFollowsColorScheme=true\nExample=folder\n'
        'Directories=apps/scalable,places/scalable\n\n'
        '[apps/scalable]\nSize=48\nMinSize=16\nMaxSize=512\nType=Scalable\nContext=Applications\n\n'
        '[places/scalable]\nSize=48\nMinSize=16\nMaxSize=512\nType=Scalable\nContext=Places\n')
main()
