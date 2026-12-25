#!/usr/bin/env python3
"""Write the colour schemes, Plasma style SVGs and Konsole colours, for TenshiSTEP and TenshiSTEP Metal."""
import base64
import os
import re
import metal
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def put(path, text):
    path = os.path.join(ROOT, path); os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'w').write(text)

# --- colour scheme -----------------------------------------------------------
def group(name, bg, alt, fg='0,0,0', dim='85,85,85'):
    return (f'[Colors:{name}]\nBackgroundNormal={bg}\nBackgroundAlternate={alt}\nForegroundNormal={fg}\n'
            f'ForegroundInactive={dim}\nForegroundActive={fg}\nForegroundLink=0,0,130\nForegroundVisited=85,0,85\n'
            'ForegroundNegative=150,0,0\nForegroundNeutral=130,80,0\nForegroundPositive=0,90,0\n'
            'DecorationFocus=85,85,85\nDecorationHover=85,85,85\n\n')
G, W = '170,170,170', '255,255,255'
def scheme_for(name, title, G, ALT, TITLE):
    scheme = f'[General]\nName={title}\nColorScheme={name}\nshadeSortColumn=false\n\n[KDE]\ncontrast=7\n\n'
    scheme += group('Window', G, ALT) + group('View', W, '240,240,240') + group('Button', G, ALT)
    scheme += group('Selection', G, '192,192,192') + group('Tooltip', W, '240,240,240') + group('Complementary', '85,85,119', '70,70,100', W, '200,200,200')
    scheme += group('Header', G, ALT)
    scheme += ('[WM]\nactiveBackground=' + TITLE + '\nactiveForeground=255,255,255\nactiveBlend=255,255,255\n'
               'inactiveBackground=' + G + '\ninactiveForeground=0,0,0\ninactiveBlend=85,85,85\n\n'
               '[ColorEffects:Disabled]\nColor=' + G + '\nColorAmount=0\nColorEffect=0\nContrastAmount=0.5\nContrastEffect=1\nIntensityAmount=0\nIntensityEffect=0\n\n'
               '[ColorEffects:Inactive]\nEnable=false\nChangeSelectionColor=false\n')
    return scheme
# The copy System Settings uses: QML lists share the "view" colour with text, so it is grey
# here with a white selection, and the widget style paints text fields white itself.
def recolour(text, name, bg):
    i = text.index(f'[Colors:{name}]'); j = text.index('\n[', i)
    part = re.sub(r'(Background(?:Normal|Alternate))=.*', rf'\1={bg}', text[i:j])
    return text[:i] + part + text[j:]
rgb = lambda c: ','.join(map(str, c))
VARIANTS = {'TenshiSTEP': ('TenshiSTEP', G, '160,160,160', '0,0,0', G),
            'TenshiSTEP-Metal': ('TenshiSTEP Metal', rgb(metal.STEEL), rgb(metal.LIST), rgb(metal.TITLE), rgb(metal.LIST))}
for name, (title, g, alt, bar, lists) in VARIANTS.items():
    short = name.replace('-', '')        # Plasma drops the hyphen from the scheme a global theme asks for
    scheme = scheme_for(short, title, g, alt, bar)
    put(f'color-schemes/{short}.colors', scheme)
    grey = recolour(recolour(scheme, 'View', lists), 'Selection', '255,255,255')
    put('style/data/GreyLists%s.colors' % name[10:], grey.replace(f'Name={title}', f'Name={title} (grey lists)', 1))
    T = f'plasma/desktoptheme/{name}/'; what = 'OPENSTEP 4.2 panels and popups' + (' in brushed steel' if name[10:] else '')
    put(T + 'colors', scheme)
    put(T + 'metadata.json', '{\n  "KPlugin": {"Id": "%s", "Name": "%s", "Description": "%s", "License": "MIT", "Version": "0.2.0"},\n  "X-Plasma-API": "5.0"\n}\n' % (name, title, what))
    put(T + 'plasmarc', '[Wallpaper]\ndefaultWallpaperTheme=TenshiSTEP\ndefaultFileSuffix=.png\ndefaultWidth=1920\ndefaultHeight=1080\n\n[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=false\n')

# --- nine-slice frames -------------------------------------------------------
KIND = {   # fill, list of (top-left, bottom-right) rings from the outside in
 'raised': ('#aaaaaa', [('#ffffff', '#000000'), (None, '#555555')]),
 'pressed': ('#ffffff', [('#ffffff', '#000000'), (None, '#555555')]),
 'sunken': ('#ffffff', [('#555555', '#ffffff'), ('#000000', '#aaaaaa')]),
 'window': ('#aaaaaa', [('#000000', '#000000'), ('#ffffff', '#555555')]),
 'tip':    ('#ffffff', [('#000000', '#000000')]),
 'white':  ('#ffffff', []),
 'none':   (None, []),
}
STEEL = {'#aaaaaa': metal.STEEL, '#ffffff': metal.LIGHT}
def frame(prefix, kind, ox, margin, grain=None):
    """Emit the nine FrameSvg elements; edges are integer pixels, never blurred.
    With a grain, the raised and pressed kinds get a brushed middle, which Plasma repeats."""
    fill, rings = KIND[kind]; steel = STEEL.get(fill) if grain and kind in ('raised', 'pressed', 'window') else None
    if steel: fill = metal.hexa(steel)
    n = max(len(rings), 1); c = 16; p = prefix + '-' if prefix else ''
    f = fill or '#000000'; op = '' if fill else ' opacity="0"'
    R = lambda x, y, w, h, col, o='': f'<rect x="{ox+x}" y="{y}" width="{w}" height="{h}" fill="{col}"{o}/>'
    far = n + c
    parts = {k: '' for k in ('topleft','top','topright','left','center','right','bottomleft','bottom','bottomright')}
    parts['center'] = R(n, n, c, c, f, op)
    for k, x, y, w, h in (('topleft',0,0,n,n),('top',n,0,c,n),('topright',far,0,n,n),('left',0,n,n,c),('right',far,n,n,c),
                          ('bottomleft',0,far,n,n),('bottom',n,far,c,n),('bottomright',far,far,n,n)):
        parts[k] = R(x, y, w, h, f, op)
    if steel:
        w, h = len(grain[0]), len(grain); data = base64.b64encode(metal.steel(None, steel, grain)).decode()
        parts['center'] = f'<image x="{ox+n}" y="{n}" width="{w}" height="{h}" xlink:href="data:image/png;base64,{data}"/>'
    for i, (tl, br) in enumerate(rings):
        tl = tl or f; end = 2 * n + c - 1 - i
        parts['top'] += R(n, i, c, 1, tl); parts['left'] += R(i, n, 1, c, tl)
        parts['bottom'] += R(n, end, c, 1, br); parts['right'] += R(end, n, 1, c, br)
        k = n - i
        parts['topleft'] += R(i, i, k, 1, tl) + R(i, i, 1, k, tl)
        parts['bottomright'] += R(far, end, k, 1, br) + R(end, far, 1, k, br)
        parts['topright'] += R(far, i, k, 1, tl) + R(end, i, 1, k, br)
        parts['bottomleft'] += R(i, far, 1, k, tl) + R(i, end, k, 1, br)
    s = ''.join(f'<g id="{p}{k}">{v}</g>' for k, v in parts.items())
    for side in ('top', 'bottom', 'left', 'right'):
        w, h = (4, margin) if side in ('top', 'bottom') else (margin, 4)
        s += f'<rect id="{p}hint-{side}-margin" x="{ox}" y="40" width="{w}" height="{h}" fill="#f0f" opacity="0"/>'
    return s
def sheet(path, frames, extra='', grain=None):
    body = ''.join(frame(p, k, i * 48, m) for i, (p, k, m) in enumerate(frames))
    put('plasma/desktoptheme/TenshiSTEP/' + path, f'<svg xmlns="http://www.w3.org/2000/svg" width="{48*len(frames)}" height="64" viewBox="0 0 {48*len(frames)} 64">{body}{extra}</svg>')
    grain = grain or metal.SMALL; step, high = len(grain[0]) + 32, len(grain) + 32
    body = ''.join(frame(p, k, i * step, m, grain) for i, (p, k, m) in enumerate(frames)) + ''.join(
        f'<rect id="{p + "-" if p else ""}hint-tile-center" x="0" y="{high - 4}" width="2" height="2" opacity="0"/>' for p, _, _ in frames)
    put('plasma/desktoptheme/TenshiSTEP-Metal/' + path, f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{step*len(frames)}" height="{high}" viewBox="0 0 {step*len(frames)} {high}">{body}{extra}</svg>')
stretch = '<rect id="hint-stretch-borders" x="0" y="60" width="2" height="2" opacity="0"/>'
for v in ('', 'opaque/', 'solid/'):
    sheet(v + 'dialogs/background.svg', [('', 'window', 4)], stretch, metal.BIG)
    sheet(v + 'widgets/panel-background.svg', [('', 'window', 3)], stretch, metal.BIG)
    sheet(v + 'widgets/tooltip.svg', [('', 'tip', 5)], stretch)
    sheet(v + 'widgets/background.svg', [('', 'window', 6)], stretch, metal.BIG)
sheet('widgets/translucentbackground.svg', [('', 'window', 6)], stretch, metal.BIG)
sheet('widgets/button.svg', [('normal', 'raised', 5), ('hover', 'none', 5), ('pressed', 'pressed', 5), ('focus', 'none', 5), ('toolbutton-hover', 'raised', 4), ('toolbutton-pressed', 'pressed', 4), ('toolbutton-focus', 'none', 4)])
sheet('widgets/lineedit.svg', [('base', 'sunken', 4), ('hover', 'none', 4), ('focus', 'none', 4)])
sheet('widgets/listitem.svg', [('normal', 'none', 3), ('pressed', 'pressed', 3), ('section', 'raised', 3)])
sheet('widgets/viewitem.svg', [('normal', 'none', 3), ('hover', 'pressed', 3), ('selected', 'pressed', 3), ('selected+hover', 'pressed', 3)])
sheet('widgets/tasks.svg', [('normal', 'raised', 4), ('focus', 'pressed', 4), ('hover', 'raised', 4), ('attention', 'pressed', 4), ('minimized', 'raised', 4)])
sheet('widgets/frame.svg', [('plain', 'none', 3), ('raised', 'raised', 4), ('sunken', 'sunken', 4)])
sheet('widgets/scrollbar.svg', [('slider', 'raised', 2), ('mouseover-slider', 'raised', 2), ('sunken-slider', 'pressed', 2),
      ('background-vertical', 'sunken', 2), ('background-horizontal', 'sunken', 2)], '<rect id="hint-scrollbar-size" x="0" y="60" width="16" height="3" opacity="0"/>')

# --- Konsole -----------------------------------------------------------------
ansi = ['0,0,0','170,0,0','0,110,0','140,90,0','0,0,170','130,0,130','0,110,120','170,170,170']
hi = ['85,85,85','220,40,40','0,150,0','190,130,0','60,60,220','180,40,180','0,150,160','255,255,255']
k = '[General]\nDescription=TenshiSTEP\nOpacity=1\n\n[Background]\nColor=255,255,255\n\n[BackgroundIntense]\nColor=255,255,255\n\n[Foreground]\nColor=0,0,0\n\n[ForegroundIntense]\nColor=0,0,0\nBold=true\n\n'
for i in range(8): k += f'[Color{i}]\nColor={ansi[i]}\n\n[Color{i}Intense]\nColor={hi[i]}\n\n'
put('konsole/TenshiSTEP.colorscheme', k)
put('konsole/TenshiSTEP.profile', '[Appearance]\nColorScheme=TenshiSTEP\nFont=Liberation Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n\n[General]\nName=TenshiSTEP\nParent=FALLBACK/\n\n[Scrolling]\nScrollBarPosition=0\n')
