#!/usr/bin/env python3
"""Write the GTK 3 and GTK 4 themes. Sizes and glyphs are the Qt widget style's, read
from glyphs.h. Both start from GTK's built-in theme, so controls not named here still work."""
import os, re, shutil, struct, zlib
import metal
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RGBA = {'#': (0, 0, 0, 255), '+': (85, 85, 85, 255), 'o': (255, 255, 255, 255), '.': (0, 0, 0, 0), 'g': (170, 170, 170, 255)}

def png(path, rows, k):
    rows = [[c for c in r for _ in range(k)] for r in rows for _ in range(k)]
    raw = b''.join(b'\0' + bytes(v for c in r for v in RGBA[c]) for r in rows)
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    with open(path, 'wb') as fh:
        fh.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>2I5B', len(rows[0]), len(rows), 8, 6, 0, 0, 0))
                 + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def glyphs():
    out = {}
    for name, w, h, body in re.findall(r'Glyph (\w+)\{(\d+), (\d+),(.*?)\};', open(os.path.join(ROOT, 'glyphs.h')).read(), re.S):
        px = ''.join(re.findall(r'"([^"]*)"', body)); w = int(w)
        out[name] = [px[i:i + w] for i in range(0, len(px), w)]
    turned = lambda g: [''.join(r[i] for r in g) for i in range(len(g[0]))]
    grey = lambda g: [r.replace('#', '+') for r in g]
    out['ArrowLeft'], out['ArrowRight'] = turned(out['ArrowUp']), turned(out['ArrowDown'])
    for n in ('Check', 'Return', 'ArrowUp', 'ArrowDown'): out[n + 'Off'] = grey(out[n])
    out['Dither'] = ['g+', '+g']
    return out

def pad(m, w, h, left=None):
    """Centre a glyph in a w x h image; GTK stretches any that are not square."""
    left = (w - len(m[0])) // 2 if left is None else left; top = (h - len(m)) // 2
    rows = [('.' * left + r).ljust(w, '.') for r in m]
    return ['.' * w] * top + rows + ['.' * w] * (h - len(m) - top)

def firm(text):
    """Make every selector here outrank the built-in theme's, however specific that is."""
    def rule(m):
        parts, depth, cur = [], 0, ''
        for c in m.group(1):
            depth += (c == '(') - (c == ')')
            if c == ',' and not depth: parts.append(cur); cur = ''
            else: cur += c
        parts.append(cur)
        return ', '.join(p.strip() + ':not(#z)' for p in parts if p.strip()) + ' {'
    return re.sub(r'(?m)^([^\n@/{}][^{}\n]*?) \{', rule, text)

def url(name):
    if name.startswith('steel'): return f'url("../assets/{name}.png")'
    return f'-gtk-scaled(url("../assets/{name}.png"), url("../assets/{name}@2.png"))'

RAISED = 'border: 1px solid; border-color: #fff #000 #000 #fff; box-shadow: inset -1px -1px #555; border-radius: 0; background-color: #aaa; background-image: none; color: #000; text-shadow: none; -gtk-icon-shadow: none; outline-offset: -4px;'
PUSHED = 'border-color: #000 #fff #fff #000; box-shadow: none; background-color: #fff; background-image: none; color: #000;'
SUNKEN = 'border: 1px solid; border-color: #555 #fff #fff #555; box-shadow: inset 1px 1px #000, inset -1px -1px #aaa; border-radius: 0; background-image: none;'

NAMES = ''.join(f'  --{n}-bg-color: {b}; --{n}-fg-color: {f};\n' for n, b, f in (
    ('window', '#aaa', '#000'), ('view', '#aaa', '#000'), ('headerbar', '#000', '#fff'), ('sidebar', '#aaa', '#000'),
    ('secondary-sidebar', '#aaa', '#000'), ('card', '#aaa', '#000'), ('dialog', '#aaa', '#000'), ('popover', '#aaa', '#000'),
    ('overview', '#aaa', '#000'), ('thumbnail', '#aaa', '#000'), ('accent', '#555', '#fff')))
ADWAITA = ':root {\n' + NAMES + '''  --headerbar-backdrop-color: #aaa; --sidebar-backdrop-color: #aaa; --secondary-sidebar-backdrop-color: #aaa;
  --accent-color: #000; --window-radius: 0; --border-color: #555; --border-opacity: 1;
}'''

# Brushed steel. Colour by colour, except on lists and in text, which stay smooth.
SMOOTH = re.compile(r'treeview|iconview|list|gridview|columnview|\brow\b|\bview\b|entry|spinbutton:|textview|selection|tooltip|calendar|content-view|levelbar')
def brushed(s):
    grey = {'#aaa': (metal.STEEL, 'steel'), '#fff': (metal.LIGHT, 'steel-light'), '#000': (metal.TITLE, 'steel-title'), '#999': ((152, 155, 160), 'steel-tab')}
    sheen = 'linear-gradient(rgba(255, 255, 255, .18), rgba(0, 0, 0, .1))'
    def rule(m):
        sel, body = m.group(1), m.group(2)
        if sel.startswith('@') or ':root' in sel or sel.endswith('arrow'): return m.group(0)
        if 'background-color: transparent' in body: return f'{sel} {{{body} background-image: none; }}'
        inner = [x for x in sel.split(', ') if x.endswith((' label', ' *'))]       # text in a control: no patch of its own
        if inner and 'background-color' in body and len(inner) < sel.count(', ') + 1:
            words = re.sub(r'(background-\w+|border-color|box-shadow): [^;]*;', '', body)
            return rule(re.match(r'(.*?)\x00(.*)', ', '.join(x for x in sel.split(', ') if x not in inner) + '\0' + body)) + f"\n{', '.join(inner)} {{{words}}}"
        colour = re.findall(r'background-color: (#\w+);', body); own = re.findall(r'background-image: (-gtk-scaled\(.*?\)\));', body)
        pressed = 'border-color: #000 #fff #fff #000' in body; control = 'border-color: #fff #000 #000 #fff' in body
        if colour and colour[-1] == '#808080':
            return f"{sel} {{{re.sub(r'background-(image|repeat|position): [^;]*;', '', body)} background-image: {url('steel-trough')}; background-repeat: repeat; }}"
        if SMOOTH.search(sel.replace('sidebar list', '')) and not control and not pressed:
            return f"{sel} {{{body.replace('background-color: #aaa', 'background-color: ' + metal.hexa(metal.LIST))}}}"
        if own and not colour and 'button' in sel: colour, control = ['#aaa'], True      # the default button's arrow
        if not colour or colour[-1] not in grey: return m.group(0)
        tone, name = grey[colour[-1]]
        layers = [(own[-1], 'no-repeat', (re.findall(r'background-position: ([^;]*);', body) or ['center'])[-1])] if own else []
        if control: layers.append((sheen, 'no-repeat', '0 0'))
        layers.append((url(name), 'repeat', '0 0'))
        body = re.sub(r'background-(image|repeat|position|color): [^;]*;', '', body)
        return (f"{sel} {{{body} background-color: {metal.hexa(tone)}; background-image: {', '.join(l[0] for l in layers)};"
                f" background-repeat: {', '.join(l[1] for l in layers)}; background-position: {', '.join(l[2] for l in layers)}; }}")
    head, rest = s.split('\n* {', 1)
    head = head.replace('#aaa', metal.hexa(metal.STEEL)).replace('headerbar-bg-color: #000', 'headerbar-bg-color: ' + metal.hexa(metal.TITLE))
    rest = '\n'.join(re.sub(r'^([^{}]+?) \{(.*)\}$', rule, line) for line in ('* {' + rest).split('\n'))
    return head + '\n' + rest

def css(v, base_import=True, steel=False):
    three = v == 3
    base = ('resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained.css' if three
            else 'resource:///org/gtk/libgtk/theme/Default/Default-light.css')
    img = lambda n: f'-gtk-icon-source: {url(n)};'
    lists = 'treeview.view, iconview, list, listview, columnview, gridview'.replace('iconview', 'iconview, .content-view') if three else 'treeview.view, iconview, list, listview, columnview > listview, gridview'
    child = 'contents' if three else 'contents'
    s = f'''/* Written by tools/gen_gtk.py. */
{f'@import url("{base}");' if base_import else ADWAITA}
''' + ''.join(f'@define-color {n} {c};\n' for n, c in (
        ('theme_bg_color', '#aaa'), ('theme_fg_color', '#000'), ('theme_base_color', '#fff'), ('theme_text_color', '#000'),
        ('theme_selected_bg_color', '#aaa'), ('theme_selected_fg_color', '#000'), ('insensitive_bg_color', '#aaa'),
        ('insensitive_fg_color', '#555'), ('insensitive_base_color', '#aaa'), ('borders', '#555'),
        ('theme_unfocused_bg_color', '#aaa'), ('theme_unfocused_fg_color', '#000'), ('theme_unfocused_base_color', '#fff'),
        ('theme_unfocused_text_color', '#000'), ('theme_unfocused_selected_bg_color', '#aaa'),
        ('theme_unfocused_selected_fg_color', '#000'), ('unfocused_borders', '#555'))) + f'''
* {{ transition: none; {'-gtk-outline-radius: 0;' if three else ''} }}
window, .background, dialog, messagedialog, assistant, notebook > stack, stackswitcher {{ background-color: #aaa; color: #000; }}
window.csd, window.csd decoration, decoration, window.csd > .titlebar, window.csd headerbar {{ border-radius: 0; }}
decoration, window.csd {{ box-shadow: 0 0 0 1px #000; }}
separator {{ background-color: #555; min-width: 1px; min-height: 1px; }}
paned > separator {{ background-image: none; background-color: #aaa; min-width: 9px; min-height: 9px; }}
*:disabled {{ color: #555; }}
{'' if three else '*:focus-visible { outline-color: #555; }'}
*:link, link, button.link, button.link label {{ color: #000082; }}

/* buttons */
button {{ {RAISED} min-height: 18px; min-width: 14px; padding: 2px 8px; font-weight: normal; }}
button:hover, button:backdrop {{ background-color: #aaa; background-image: none; border-color: #fff #000 #000 #fff; box-shadow: inset -1px -1px #555; color: #000; }}
button:active, button:checked, button:checked:hover, button:checked:backdrop, button:active:hover {{ {PUSHED} }}
button:disabled, button:disabled label, button:disabled:backdrop {{ background-color: #aaa; background-image: none; border-color: #fff #000 #000 #fff; color: #555; }}
button.image-button {{ padding: 2px 4px; }}
button.default:not(:disabled), button.suggested-action {{ background-image: {url('Return')}; background-repeat: no-repeat; background-position: right center; padding-right: 26px; }}
button.suggested-action.image-button, button.default.image-button {{ background-image: none; padding-right: 4px; }}
button.destructive-action {{ color: #960000; }}
{'button.destructive-action label { color: #960000; }'}
button.flat, toolbar button, .toolbar button, button.link {{ background-color: transparent; border-color: transparent; box-shadow: none; }}
button.flat:hover:not(:disabled), toolbar button:hover, .toolbar button:hover {{ border-color: #fff #000 #000 #fff; box-shadow: inset -1px -1px #555; }}
button.flat:active, button.flat:checked, toolbar button:checked, toolbar button:active {{ {PUSHED} }}
.linked > button, .linked > entry, .linked > combobox > box > button {{ border-radius: 0; }}

/* pop-ups: 20 px high with the raised nub */
combobox > box > button.combo, combobox button.combo, dropdown > button {{ min-height: 16px; padding: 1px 6px; }}
combobox arrow, dropdown > button arrow {{ {img('Nub')} min-width: 16px; min-height: 16px; -gtk-icon-size: 16px; {'-gtk-icon-transform: none;' if three else ''} }}
menubutton arrow {{ {img('Nub')} min-width: 16px; min-height: 16px; -gtk-icon-size: 16px; {'' if three else img('Nub').replace('-gtk-icon-source', 'background-image') + ' background-repeat: no-repeat; background-position: center; background-size: 16px 16px; -gtk-icon-source: none; -gtk-icon-transform: none; transform: none;'} }}

/* check boxes and radio buttons */
checkbutton check, treeview.view check, treeview.view.check, menu menuitem check, menuitem check, popover modelbutton check, check {{ min-width: 13px; min-height: 13px; padding: 0; -gtk-icon-size: 13px; {RAISED} }}
check:checked, check:checked:hover, check:checked:backdrop, treeview.view.check:checked, treeview.view.check:selected {{ {RAISED} {img('CheckBox')} }}
check:hover, check:backdrop, check:active {{ {RAISED} }}
check:active:not(:checked) {{ background-color: #fff; }}
check:indeterminate {{ {img('CheckMixed')} }}
check:disabled {{ {RAISED} color: #555; }}
check:checked:disabled {{ {img('CheckBoxOff')} }}
radio, radio:hover, radio:backdrop, radio:disabled, treeview.view.radio {{ min-width: 15px; min-height: 15px; padding: 0; border: none; box-shadow: none; background: none; -gtk-icon-size: 15px; {img('RadioOff')} }}
radio:checked, radio:checked:hover, radio:checked:backdrop, treeview.view.radio:checked {{ border: none; box-shadow: none; background: none; {img('RadioOn')} }}
switch {{ {SUNKEN} background-color: #808080; min-height: 18px; min-width: 44px; padding: 0; color: transparent; }}
switch:checked, switch:backdrop, switch:disabled {{ background-color: #808080; color: transparent; }}
switch:checked {{ background-color: #fff; }}
switch image, switch:disabled image, switch image:disabled {{ color: transparent; -gtk-icon-source: none; }}
switch slider, switch:checked > slider, switch slider:backdrop {{ {RAISED} min-width: 20px; min-height: 16px; margin: 1px; }}

/* fields: text stays white, whatever is around it */
entry, spinbutton:not(.vertical), spinbutton.vertical entry, textview, textview text, .view text {{ background-color: #fff; color: #000; caret-color: #000; }}
entry, spinbutton:not(.vertical) {{ {SUNKEN} min-height: 20px; padding: 1px 5px; }}
entry:focus, entry:focus-within, spinbutton:focus, spinbutton:focus-within {{ border-color: #555 #fff #fff #555; box-shadow: inset 1px 1px #000, inset -1px -1px #aaa; outline: none; }}
entry:disabled, spinbutton:disabled {{ background-color: #aaa; color: #555; }}
spinbutton:not(.vertical) entry, spinbutton:not(.vertical) > text {{ border: none; box-shadow: none; background: none; min-height: 18px; }}
spinbutton:not(.vertical) button {{ {RAISED} min-width: 12px; padding: 0 1px; margin: 1px 0; }}
spinbutton:not(.vertical) button:active {{ {PUSHED} }}
spinbutton:not(.vertical) button:disabled {{ background-color: #aaa; color: #555; }}
label:disabled, *:disabled > label, button label:disabled {{ color: #555; opacity: 1; {'' if three else 'filter: none;'} }}
selection, entry selection, textview text selection, entry > text > selection, label selection {{ background-color: #aaa; color: #000; }}
label selection {{ background-color: #fff; }}

/* lists: grey, the selected row white */
{lists}, .view:not(text):not(textview) {{ background-color: #aaa; color: #000; }}
textview.view, textview.view text {{ background-color: #fff; color: #000; }}
row, listview > row, .view row {{ border-radius: 0; background-color: transparent; }}
row:hover, listview > row:hover {{ background-color: #b4b4b4; }}
row:selected, listview > row:selected, gridview > child:selected, treeview.view:selected, treeview.view:selected:focus, iconview:selected, .view:selected, row:selected:hover {{ background-color: #fff; color: #000; outline-color: #555; border-radius: 0; }}
row:selected label, row:selected image {{ color: #000; }}
row:selected button {{ border-color: #fff #000 #000 #fff; }}
treeview.view header button, columnview > header > button, treeview.view header button:hover, treeview.view header button:backdrop {{ {RAISED} min-height: 16px; padding: 1px 6px; font-weight: normal; }}
scrolledwindow.frame, scrolledwindow.has-frame, frame.view, scrolledwindow > viewport.frame {{ {SUNKEN} padding: 2px; }}
frame > border, frame:not(.view) {{ border: 1px solid #555; border-radius: 0; box-shadow: {'none' if three else 'inset 1px 1px #fff, 1px 1px #fff'}; }}
frame.flat > border, frame.flat {{ border: none; box-shadow: none; }}
{'frame > border { box-shadow: inset 1px 1px #fff, 1px 1px #fff; } frame { border: none; }' if three else ''}
.sidebar, stacksidebar, placessidebar, stacksidebar list {{ background-color: #aaa; }}

/* scrollers */
scrollbar, scrollbar:backdrop {{ background-color: #aaa; border: none; }}
scrollbar.vertical {{ border-left: 1px solid #000; }}
scrollbar.horizontal {{ border-top: 1px solid #000; }}
scrollbar trough {{ background-color: #808080; background-image: {url('Dither')}; background-repeat: repeat; border: 1px solid #aaa; border-radius: 0; margin: 0; padding: 0; }}
scrollbar slider, scrollbar slider:hover, scrollbar slider:active, scrollbar slider:backdrop, scrollbar.overlay-indicator:not(.dragging):not(.hovering) slider {{ {RAISED} margin: 0; min-width: 14px; min-height: 14px; background-image: {url('Dimple')}; background-repeat: no-repeat; background-position: center; opacity: 1; }}
scrollbar.vertical slider {{ min-height: 22px; }}
scrollbar.horizontal slider {{ min-width: 22px; }}
scrollbar slider:disabled {{ background-image: none; }}
'''
    if three:
        s += f'''scrollbar {{ -GtkScrollbar-has-backward-stepper: false; -GtkScrollbar-has-forward-stepper: true; -GtkScrollbar-has-secondary-backward-stepper: true; }}
scrollbar button, scrollbar button:hover, scrollbar button:backdrop, scrollbar button:disabled {{ {RAISED} min-width: 14px; min-height: 14px; padding: 0; margin: 0 1px 1px 1px; }}
scrollbar button:active {{ {PUSHED} }}
scrollbar.vertical button.up {{ {img('ArrowUp')} }}
scrollbar.vertical button.down {{ {img('ArrowDown')} }}
scrollbar.horizontal button.up {{ {img('ArrowLeft')} }}
scrollbar.horizontal button.down {{ {img('ArrowRight')} }}
'''
    s += f'''
/* sliders and progress */
scale {{ padding: 4px; min-height: 18px; }}
scale trough {{ {SUNKEN} background-color: #808080; min-height: 16px; min-width: 16px; padding: 0; }}
scale highlight, scale fill, scale trough highlight {{ background: none; border: none; box-shadow: none; }}
scale slider, scale slider:hover, scale slider:active, scale slider:backdrop {{ {RAISED} min-width: 24px; min-height: 14px; margin: 0; background-image: {url('Dimple')}; background-repeat: no-repeat; background-position: center; }}
scale.vertical slider {{ min-width: 14px; min-height: 24px; }}
progressbar > trough, progressbar trough {{ {SUNKEN} background-color: #808080; min-height: 12px; min-width: 12px; padding: 1px; }}
progressbar > trough > progress, progressbar progress {{ background-color: #fff; background-image: none; border: none; border-radius: 0; min-height: 12px; min-width: 12px; margin: 0; box-shadow: none; }}
levelbar trough {{ {SUNKEN} background-color: #808080; padding: 1px; }}
levelbar block {{ border-radius: 0; border: none; min-height: 10px; min-width: 10px; }}
levelbar block.filled {{ background-color: #fff; }}
levelbar block.empty {{ background-color: transparent; }}

/* tabs */
notebook, notebook > header, notebook > stack, notebook > stack:not(:only-child) {{ background-color: #aaa; border: none; }}
notebook > header.top {{ border-bottom: 1px solid #fff; }}
notebook > header.bottom {{ border-top: 1px solid #000; }}
notebook > header.left {{ border-right: 1px solid #fff; }}
notebook > header.right {{ border-left: 1px solid #000; }}
notebook > header > tabs {{ margin: 0; }}
notebook > header tab, notebook > header > tabs > tab {{ {RAISED} background-color: #999; min-height: 18px; padding: 1px 12px; margin: 2px 0 0 0; font-weight: normal; color: #000; }}
notebook > header tab:hover {{ background-color: #999; }}
notebook > header tab:checked, notebook > header tab:checked:backdrop {{ background-color: #aaa; box-shadow: inset -1px 0 #555; margin-top: 0; color: #000; }}
notebook > header.top tab:checked {{ border-bottom-color: #aaa; }}
notebook > header.bottom tab:checked {{ border-top-color: #aaa; }}
notebook > header.left tab:checked {{ border-right-color: #aaa; }}
notebook > header.right tab:checked {{ border-left-color: #aaa; }}

/* menus */
menubar, .menubar, popover.menu > contents {{ background-color: #aaa; }}
menubar {{ box-shadow: inset 0 -1px #555; padding: 0; }}
menubar > menuitem, menubar > item {{ min-height: 18px; padding: 2px 8px; color: #000; }}
menubar > menuitem:hover, menubar > item:selected {{ background-color: #fff; color: #000; box-shadow: none; }}
menu, .menu, .context-menu {{ background-color: #aaa; border: 1px solid #000; border-radius: 0; padding: 0; margin: 0; }}
menu menuitem {{ {RAISED} min-height: 16px; padding: 1px 6px 2px 6px; }}
menu menuitem:hover, menu menuitem:hover * {{ background-color: #fff; color: #000; }}
menu menuitem:disabled {{ color: #555; }}
menu menuitem arrow, modelbutton arrow {{ {img('Submenu')} min-width: 7px; min-height: 7px; -gtk-icon-size: 7px; }}
menu menuitem check, menu menuitem check:hover, menu menuitem radio, menuitem check:checked, menuitem radio:checked, modelbutton check {{ border: none; box-shadow: none; background: none; min-width: 13px; min-height: 13px; -gtk-icon-size: 13px; }}
menu menuitem check:not(:checked), menu menuitem radio:not(:checked) {{ -gtk-icon-source: none; }}
menu menuitem check:checked, menu menuitem radio:checked {{ {img('CheckBox')} }}
menu separator {{ background-color: #555; margin: 0; min-height: 2px; }}
popover, popover.background, popover > {child}, popover > arrow {{ background-color: #aaa; border: 1px solid #000; border-radius: 0; {'box-shadow: inset 1px 1px #fff, inset -1px -1px #555;' if three else ''} color: #000; }}
{'' if three else 'popover.background { background: none; border: none; } popover > contents { box-shadow: inset 1px 1px #fff, inset -1px -1px #555; padding: 3px; }'}
modelbutton {{ border-radius: 0; min-height: 18px; padding: 1px 8px; }}
modelbutton:hover, modelbutton:selected {{ background-color: #fff; color: #000; }}
tooltip, tooltip.background {{ background-color: #fff; color: #000; border: 1px solid #000; border-radius: 0; box-shadow: none; }}
tooltip * {{ color: #000; background: none; }}
tooltip decoration {{ box-shadow: none; }}

/* windows that draw their own title bar */
headerbar, .titlebar:not(headerbar), headerbar.default-decoration, .titlebar.default-decoration {{ background-color: #000; background-image: none; color: #fff; border: 1px solid; border-color: #aaa #555 #555 #aaa; border-radius: 0; box-shadow: 0 1px #000; min-height: 21px; padding: 0 3px; }}
headerbar:backdrop, .titlebar:backdrop:not(headerbar), headerbar.default-decoration:backdrop {{ background-color: #aaa; background-image: none; color: #000; border-color: #fff #555 #555 #fff; }}
headerbar .title, headerbar .subtitle, .titlebar .title, headerbar > * label.title {{ color: #fff; font-weight: bold; padding: 0 6px; }}
headerbar:backdrop .title, headerbar:backdrop .subtitle, .titlebar:backdrop .title {{ color: #000; }}
headerbar button, headerbar button:backdrop {{ margin-top: 3px; margin-bottom: 3px; color: #000; }}
headerbar button.flat:not(:checked):not(:active), headerbar menubutton > button:not(:checked) {{ {RAISED} }}
headerbar stackswitcher button {{ margin: 3px 0; }}
headerbar button label, headerbar button image {{ color: #000; }}
headerbar button:checked, headerbar button:active, headerbar button:checked:backdrop, headerbar button.flat:checked {{ {PUSHED} }}
{'headerbar button.titlebutton, .titlebar button.titlebutton' if three else 'windowcontrols > button > image'} {{ {RAISED} min-width: 13px; min-height: 13px; padding: 0; margin: {'2px 1px' if three else '0'}; -gtk-icon-size: 10px; }}
{f'button.titlebutton.close > image {{ {img("Close")} }}' if three else ''}
{f'button.titlebutton.minimize > image, button.titlebutton.maximize > image {{ {img("Miniaturize")} }}' if three else ''}
{'' if three else 'windowcontrols > button, windowcontrols > button:hover, windowcontrols > button:active, windowcontrols > button:backdrop { background: none; border: none; box-shadow: none; padding: 0; margin: 0 2px; min-width: 15px; min-height: 15px; }'}
{'' if three else f'windowcontrols > button.close > image {{ {img("Close")} }} windowcontrols > button.minimize > image, windowcontrols > button.maximize > image {{ {img("Miniaturize")} }}'}
{'' if three else 'windowcontrols { margin: 0 4px; } headerbar { min-height: 30px; } headerbar > windowhandle > box, headerbar > windowhandle > box > box { padding: 0; }'}
expander, treeview.view.expander {{ color: #000; }}
statusbar, toolbar, .toolbar, actionbar, actionbar > revealer > box, searchbar, searchbar > revealer > box {{ background-color: #aaa; background-image: none; }}
infobar, infobar > revealer > box {{ background-color: #aaa; color: #000; border: none; box-shadow: none; }}
calendar {{ {SUNKEN} background-color: #fff; color: #000; }}
calendar:selected, calendar > grid > label.day-number:selected {{ background-color: #aaa; color: #000; border-radius: 0; }}
'''
    s = '\n'.join(re.sub(r'\} (?=[a-z])', '}\n', line) for line in s.split('\n'))   # one rule to a line
    if three: s = re.sub(r' -gtk-icon-size: \d+px;', '', s)
    if not base_import: s += ('''
headerbar windowtitle label { color: #fff; }
headerbar:backdrop windowtitle label { color: #000; }
.card, list.boxed-list, list.content { background-color: #aaa; border-radius: 0; box-shadow: 0 0 0 1px #555, inset 1px 1px #fff; }
.navigation-sidebar, .sidebar-pane, .content-pane { background-color: #aaa; }
''')
    if steel: s = brushed(s)
    head, body = s.split('\n* {', 1)
    return head + '\n' + firm('* {' + body)

def main(name, steel=False):
    OUT = os.path.join(ROOT, 'gtk', name)
    shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT + '/assets')
    g = glyphs()
    g['CheckBox'], g['CheckBoxOff'] = pad(g['Check'], 13, 13), pad(g['CheckOff'], 13, 13)
    g['Nub'], g['Submenu'] = pad(g['Nub'], 16, 16), pad(g['Submenu'], 7, 7)
    for n in ('ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'): g[n] = pad(g[n], 14, 14)
    g['Return'] = pad(g['Return'], 21, 10, 0)
    g['CheckMixed'] = pad(['#######', '#######'], 13, 13)
    for n, rows in g.items():
        for k, suffix in ((1, ''), (2, '@2')): png(f'{OUT}/assets/{n}{suffix}.png', rows, k)
    for v in (3, 4):
        d = f'{OUT}/gtk-{v}.0'; os.makedirs(d)
        for sheet in ('gtk.css', 'gtk-dark.css'): open(f'{d}/{sheet}', 'w').write(css(v, steel=steel))
    # libadwaita ignores themes; install.sh points the user's own GTK 4 style sheet at this.
    open(f'{OUT}/gtk-4.0/adwaita.css', 'w').write(css(4, False, steel))
    open(OUT + '/index.theme', 'w').write('[Desktop Entry]\nType=X-GNOME-Metatheme\nName=' + name.replace('-', ' ') + '\nComment=OPENSTEP 4.2 look for GTK 3 and GTK 4\nEncoding=UTF-8\n\n[X-GNOME-Metatheme]\nGtkTheme=' + name + '\nIconTheme=TenshiSTEP\nCursorTheme=TenshiSTEP-Pointers\n')
    if steel:
        for n, c in (('steel', metal.STEEL), ('steel-light', metal.LIGHT), ('steel-title', metal.TITLE), ('steel-tab', (152, 155, 160)), ('steel-trough', metal.TROUGH)):
            metal.steel(f'{OUT}/assets/{n}.png', c)
main('TenshiSTEP')
main('TenshiSTEP-Metal', True)
