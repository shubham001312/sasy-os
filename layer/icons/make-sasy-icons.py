# Makes the Sasy icon theme (layer/icons/Sasy): system apps get a rounded tile in Sasy's royal colours with a
# white Material Symbols glyph. Downloaded apps keep their own logos (the theme looks in hicolor first).
# Run once when changing the icons; the SVGs it writes are kept in the repo, so installs do not need it.
#   python3 -m venv /tmp/ft && /tmp/ft/bin/pip install fonttools && /tmp/ft/bin/python make-sasy-icons.py
import os, sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.transformPen import TransformPen

FONT = "/usr/share/fonts/ttf-material-symbols-variable/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Sasy", "scalable", "apps")

# colours: deep top -> bottom gradients, no yellow
PAL = {
    "slate":    ("#6c7a9c", "#353f59"),
    "night":    ("#3a3f52", "#16181f"),
    "sapphire": ("#4f8dff", "#1f47c9"),
    "indigo":   ("#7a83ff", "#3b3fb5"),
    "violet":   ("#b07bff", "#6236c9"),
    "rose":     ("#ff7aa6", "#c2366a"),
    "coral":    ("#ff8a6b", "#d2452c"),
    "teal":     ("#3fd0c2", "#14807a"),
    "emerald":  ("#46dc8f", "#1a9455"),
}
# glyph, colour, icon names (as apps and KDE ask for them)
ICONS = [
    # never use names that other icons start with (preferences-system, preferences-desktop, folder-open): Plasma
    # falls back from "preferences-desktop-keyboard" to "preferences-desktop" inside this theme first, so every
    # settings page showed the same gear (found 9 Dec 2026)
    ("settings", "slate", ["sasy-settings", "systemsettings", "org.kde.systemsettings"]),
    ("folder", "sapphire", ["org.kde.dolphin", "system-file-manager"]),
    ("terminal", "night", ["utilities-terminal", "kitty", "org.kde.konsole", "terminal"]),
    ("calculate", "coral", ["accessories-calculator", "org.kde.kcalc", "kcalc"]),
    ("edit_note", "indigo", ["accessories-text-editor", "kate", "kwrite", "org.kde.kate", "org.kde.kwrite"]),
    ("photo_library", "rose", ["gwenview", "org.kde.gwenview", "multimedia-photo-viewer"]),
    ("description", "violet", ["okular", "org.kde.okular", "application-pdf-viewer"]),
    ("play_circle", "coral", ["mpv", "multimedia-video-player", "io.mpv.Mpv"]),
    ("monitoring", "emerald", ["utilities-system-monitor", "org.kde.plasma-systemmonitor", "btop"]),
    ("memory", "emerald", ["nvtop"]),
    ("storefront", "sapphire", ["org.gnome.Software", "org.kde.discover", "system-software-install", "plasmadiscover"]),
    ("folder_zip", "slate", ["ark", "org.kde.ark", "utilities-file-archiver"]),
    ("delete", "slate", ["user-trash", "user-trash-full"]),
    ("apps", "indigo", ["view-app-grid", "sasy-launchpad"]),
    ("screenshot_region", "teal", ["accessories-screenshot", "org.kde.spectacle", "sasy-screenshot"]),
    ("tune", "teal", ["multimedia-volume-control", "org.pulseaudio.pavucontrol", "pavucontrol"]),
    ("mood", "coral", ["preferences-desktop-emoticons", "org.kde.plasma.emojier"]),
    ("toggle_on", "indigo", ["sasy-control-centre"]),
    ("list_alt", "slate", ["kmenuedit", "org.kde.kmenuedit"]),
]

def load_font():
    f = TTFont(FONT)
    return instancer.instantiateVariableFont(f, {"FILL": 1, "wght": 500, "GRAD": 0, "opsz": 48})

def ligatures(font):
    cmap = font.getBestCmap()
    found = {}
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for st in lookup.SubTable:
            if st.LookupType == 7:            # extension
                st = st.ExtSubTable
            if getattr(st, "LookupType", None) != 4:
                continue
            for first, ligs in st.ligatures.items():
                for lig in ligs:
                    found[(first, tuple(lig.Component))] = lig.LigGlyph
    def glyph(name):
        key = (cmap[ord(name[0])], tuple(cmap[ord(c)] for c in name[1:]))
        return found[key]
    return glyph

def path_for(font, gname, box=34.0, centre=32.0):
    gs = font.getGlyphSet()
    bp = BoundsPen(gs); gs[gname].draw(bp)
    x0, y0, x1, y1 = bp.bounds
    s = box / max(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    pen = SVGPathPen(gs)
    # scale, flip y, centre in the tile
    t = TransformPen(pen, (s, 0, 0, -s, centre - cx * s, centre + cy * s))
    gs[gname].draw(t)
    return pen.getCommands()

def svg(d, top, bottom):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs>
<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>
<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".22"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></linearGradient>
</defs>
<rect x="4" y="4" width="56" height="56" rx="16" fill="url(#g)"/>
<rect x="4" y="4" width="56" height="56" rx="16" fill="url(#h)"/>
<rect x="4.5" y="4.5" width="55" height="55" rx="15.5" fill="none" stroke="#fff" stroke-opacity=".14"/>
<path d="{d}" fill="#fff"/>
</svg>
'''

def main():
    font = load_font()
    glyph = ligatures(font)
    os.makedirs(OUT, exist_ok=True)
    for name, colour, targets in ICONS:
        d = path_for(font, glyph(name))
        top, bottom = PAL[colour]
        body = svg(d, top, bottom)
        for t in targets:
            with open(os.path.join(OUT, t + ".svg"), "w") as f:
                f.write(body)
        print(f"{name:18} -> {', '.join(targets)}")
    with open(os.path.join(os.path.dirname(OUT), "..", "index.theme"), "w") as f:
        f.write("""[Icon Theme]
Name=Sasy
Comment=Sasy system icons; downloaded apps keep their own logos
Inherits=hicolor,breeze-dark,breeze
Directories=scalable/apps

[scalable/apps]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=Applications
""")

if __name__ == "__main__":
    sys.exit(main())
