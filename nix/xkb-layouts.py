# The short names of keyboard layouts, for services/Xkb.qml: run by
# nix/package.nix at build time over xkeyboard-config's rules files.
#
#   python3 xkb-layouts.py <out.json> <evdev.xml> [<evdev.extras.xml> ...]
#
# Writes one JSON object: each layout's and variant's description (the name
# niri reports, e.g. "English (US)", "German (no dead keys)") to its
# shortDescription ("en", "de"), the indicator xkeyboard-config gives it. A
# variant without its own shortDescription takes its layout's. The first
# file wins where two describe the same name.
import json
import sys
import xml.etree.ElementTree as ET

names = {}


def add(item, fallback):
    desc = (item.findtext("description") or "").strip()
    short = (item.findtext("shortDescription") or "").strip() or fallback
    if desc and short:
        names.setdefault(desc, short)
    return short


for path in sys.argv[2:]:
    for layout in ET.parse(path).getroot().iter("layout"):
        item = layout.find("configItem")
        if item is None:
            continue
        short = add(item, "")
        for variant in layout.iter("variant"):
            vitem = variant.find("configItem")
            if vitem is not None:
                add(vitem, short)

with open(sys.argv[1], "w", encoding="utf-8") as out:
    json.dump(names, out, ensure_ascii=False, sort_keys=True, indent=1)
    out.write("\n")
