#!/usr/bin/env python3
"""Draw the Tribunus icons: Armatos's own folders and places.

Writes SVGs into packages/armatos-tribunus/usr/share/icons/Tribunus/scalable/.
Folders are porphyry cases with a gilt rim and a gilt sign for what they hold;
everything else comes from Adwaita (the theme inherits it).
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "packages/armatos-tribunus/usr/share/icons/Tribunus/scalable")

GILT = "#EAC55E"
GILT_MID = "#C9A227"
GILT_DEEP = "#8A6518"

DEFS = f"""<defs>
  <linearGradient id="body" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#9E2129"/><stop offset="1" stop-color="#5E0E18"/>
  </linearGradient>
  <linearGradient id="back" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#6E1219"/><stop offset="1" stop-color="#3E0810"/>
  </linearGradient>
  <linearGradient id="gilt" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{GILT}"/><stop offset="1" stop-color="{GILT_MID}"/>
  </linearGradient>
  <linearGradient id="bronze" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="#7A5416"/><stop offset=".45" stop-color="#E2B95A"/><stop offset="1" stop-color="#6E4A12"/>
  </linearGradient>
</defs>"""

# The case: a back with its tab, the front, a gilt rim and a gilt rule.
FOLDER = f"""
  <path d="M5 13 a3 3 0 0 1 3 -3 h15 l5 5 h28 a3 3 0 0 1 3 3 v34 H5 Z" fill="url(#back)"/>
  <rect x="4" y="20" width="56" height="37" rx="3" fill="url(#body)" stroke="{GILT_DEEP}" stroke-width="1"/>
  <rect x="5.5" y="21.5" width="53" height="34" rx="2" fill="none" stroke="url(#gilt)" stroke-width="1.4"/>
  <path d="M8 26 h48" stroke="{GILT_MID}" stroke-width="1" stroke-dasharray="2.2 1.4" opacity=".8"/>
  <path d="M5.5 22 h53" stroke="#fff" stroke-opacity=".22" stroke-width="1"/>"""

# Signs, drawn in gilt in the middle of the case (centre about 32,41).
G = f'fill="url(#gilt)" stroke="{GILT_DEEP}" stroke-width=".6"'
def line(w=2.6):
    return f'fill="none" stroke="url(#gilt)" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"'


L = line()
SIGNS = {
    "folder": "",
    "folder-documents": f'<path d="M24 31 h11 l5 5 v15 H24 Z" {G}/><path d="M27 40 h10 M27 44 h10 M27 48 h7" stroke="#5E0E18" stroke-width="1.4"/>',
    "folder-download": f'<path d="M32 30 v14 M26 39 l6 6 l6 -6 M24 50 h16" {L}/>',
    "folder-music": f'<path d="M29 47 V33 l11 -3 v14" {L}/><ellipse cx="26.5" cy="47.5" rx="3.6" ry="2.8" {G}/><ellipse cx="37.5" cy="44.5" rx="3.6" ry="2.8" {G}/>',
    "folder-pictures": f'<rect x="22" y="31" width="20" height="18" rx="1.5" fill="none" stroke="url(#gilt)" stroke-width="2"/><path d="M24 47 l6 -7 l4 4 l3 -3 l4 6 Z" {G}/><circle cx="37" cy="35.5" r="2" {G}/>',
    "folder-publicshare": f'<path d="M26 40 L38 34 M26 40 L38 46" {line(2)}/><circle cx="26" cy="40" r="3.4" {G}/><circle cx="38" cy="34" r="3.4" {G}/><circle cx="38" cy="46" r="3.4" {G}/>',
    "folder-templates": f'<path d="M24 31 h11 l5 5 v15 H24 Z" fill="none" stroke="url(#gilt)" stroke-width="2" stroke-dasharray="3 2"/>',
    "folder-videos": f'<path d="M27 31 L41 40 L27 49 Z" {G}/>',
    "user-desktop": f'<rect x="22" y="31" width="20" height="13" rx="1.5" fill="none" stroke="url(#gilt)" stroke-width="2.2"/><path d="M28 49 h8 M32 44 v5" {line(2.2)}/>',
    "user-home": f'<path d="M22 41 L32 32 L42 41" {L}/><path d="M25 39.5 V49 h14 V39.5" {line(2.2)}/><path d="M30 49 v-5 h4 v5" fill="url(#gilt)"/>',
    "folder-remote": f'<circle cx="32" cy="40" r="8" fill="none" stroke="url(#gilt)" stroke-width="2"/><path d="M24 40 h16 M32 32 c-4 4 -4 12 0 16 M32 32 c4 4 4 12 0 16" fill="none" stroke="url(#gilt)" stroke-width="1.5"/>',
}

# Every name a file manager might ask for, and the case it gets.
ALIASES = {
    "folder": ["folder", "inode-directory", "folder-open", "folder-drag-accept", "folder-visiting"],
    "folder-documents": ["folder-documents"],
    "folder-download": ["folder-download", "folder-downloads"],
    "folder-music": ["folder-music"],
    "folder-pictures": ["folder-pictures", "folder-images"],
    "folder-publicshare": ["folder-publicshare", "folder-public"],
    "folder-templates": ["folder-templates"],
    "folder-videos": ["folder-videos"],
    "user-desktop": ["user-desktop", "folder-desktop"],
    "user-home": ["user-home", "folder-home"],
    "folder-remote": ["folder-remote", "folder-network"],
}

# The wastebasket is a bronze urn; full, it has a lid of crumpled papers.
def urn(full):
    papers = (f'<path d="M22 15 q4 -6 9 -2 q5 -5 10 0 q4 -3 6 3 Z" fill="#F2EBDD" stroke="#A99D8F" stroke-width=".8"/>'
              if full else "")
    return f"""{papers}
  <path d="M17 16 h30 l-1 4 H18 Z" fill="url(#bronze)" stroke="{GILT_DEEP}" stroke-width=".8"/>
  <path d="M19 20 h26 c0 6 4 10 4 18 c0 10 -7 17 -17 17 s-17 -7 -17 -17 c0 -8 4 -12 4 -18 Z" fill="url(#bronze)" stroke="{GILT_DEEP}" stroke-width="1"/>
  <path d="M17 34 h30" stroke="#5E0E18" stroke-width="3"/>
  <path d="M19 34 h26" stroke="{GILT}" stroke-width=".8" stroke-dasharray="2 1.5"/>
  <path d="M24 55 h16 l2 4 H22 Z" fill="url(#bronze)" stroke="{GILT_DEEP}" stroke-width=".8"/>"""


def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">\n{DEFS}\n{body}\n</svg>\n'


def write(context, name, content):
    d = os.path.join(OUT, context)
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, name + ".svg"), "w") as f:
        f.write(content)


def main():
    for sign, names in ALIASES.items():
        icon = svg(FOLDER + "\n  " + SIGNS[sign])
        for n in names:
            write("mimetypes" if n == "inode-directory" else "places", n, icon)
    write("places", "user-trash", svg(urn(False)))
    write("places", "user-trash-full", svg(urn(True)))
    print("icons written to", OUT)


if __name__ == "__main__":
    main()
