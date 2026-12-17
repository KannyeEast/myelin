# Turns a gallery run (raw grabs, run.json, tokens.json from the gallery
# shell) into the designer's folder: cropped PNGs in <state>/<scenario>.png,
# index.html (the contact sheet), tokens.md, coverage.md, README.md, and
# with --zip the zip of it all.
#
# Usage: finish.py --run DIR --out DIR --scenarios FILE --coverage FILE
#                  [--draft] [--partial] [--zip FILE]
#
# --draft: the offscreen smoke run (stamped, never zipped); --partial: a run
# of some scenarios only (no check that all ran, no zip).
import argparse
import html
import json
import os
import sys
import zipfile

from PIL import Image, ImageChops

ap = argparse.ArgumentParser()
ap.add_argument("--run", required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--scenarios", required=True)
ap.add_argument("--coverage", required=True)
ap.add_argument("--draft", action="store_true")
ap.add_argument("--partial", action="store_true")
ap.add_argument("--zip")
a = ap.parse_args()

run = json.load(open(os.path.join(a.run, "run.json")))["results"]
tokens = json.load(open(os.path.join(a.run, "tokens.json")))
scenarios = json.load(open(a.scenarios))["scenarios"]
coverage = json.load(open(a.coverage))
scale = tokens["screen"]["scale"] or 1
names = {s["name"] for s in scenarios}
problems = []

# Every scenario the coverage table names exists
for row in coverage["rows"]:
    for n in row.get("scenarios", []):
        if n not in names:
            problems.append(f"coverage.json: {row['view']} / {row['branch']}: no scenario {n}")
    if not row.get("scenarios") and not row.get("unreachable"):
        problems.append(f"coverage.json: {row['view']} / {row['branch']}: neither scenarios nor unreachable")

os.makedirs(a.out, exist_ok=True)


def crop(im):
    """The drawn part plus a margin: everything that differs from the corner
    (transparent with the GPU renderer, black with the software one)."""
    rgba = im.convert("RGBA")
    corner = rgba.getpixel((0, 0))
    bbox = ImageChops.difference(rgba, Image.new("RGBA", rgba.size, corner)).getbbox(alpha_only=False)
    if bbox is None:
        return rgba, False
    m = int(24 * scale)
    x0, y0, x1, y1 = bbox
    return rgba.crop((max(0, x0 - m), max(0, y0 - m), min(rgba.width, x1 + m), min(rgba.height, y1 + m))), True


shots = []
for r in run:
    state, _, scen = r["name"].partition("/")
    rel = f"{state}/{scen}.png"
    entry = dict(r, state=state, scenario=scen, rel=rel)
    raw = os.path.join(a.run, "raw", r["file"])
    if not r["ok"] or not os.path.exists(raw):
        problems.append(f"{r['name']}: no image")
        entry["ok"] = False
        shots.append(entry)
        continue
    im = Image.open(raw)
    if r["target"] in ("island", "side"):
        im, drawn = crop(im)
        if not drawn:
            problems.append(f"{r['name']}: nothing drawn")
    os.makedirs(os.path.join(a.out, state), exist_ok=True)
    im.save(os.path.join(a.out, rel))
    entry["w"], entry["h"] = im.size
    shots.append(entry)

missing = names - {r["name"] for r in run}

# ---- tokens.md

t = tokens["theme"]
lines = [
    "# Tokens",
    "",
    "The current values, read from the running shell (`shell/theme/Theme.qml` and the settings",
    "defaults in `shell/registry/CoreSettings.qml`). Sizes are in logical pixels; the images are at",
    f"{scale:g}x.",
    "",
    "## Palette (settings `palette`: the colours of `theme.source` \"palette\")",
    "",
    "| key | value |",
    "|---|---|",
]
lines += [f"| `{k}` | `{v}` |" for k, v in tokens["palette"].items()]
lines += [
    "",
    "## Fonts (settings `fonts`)",
    "",
    "| key | value | resolves to |",
    "|---|---|---|",
    f"| `mono` | `{tokens['fonts']['mono']}` | {tokens['resolvedFonts']['mono']} |",
    f"| `ui` | `{tokens['fonts']['ui']}` | {tokens['resolvedFonts']['ui']} |",
    f"| `size` | {tokens['fonts']['size']} | (the island's unit, Theme.unit; its text is this times island.scale, Theme.fontSize) |",
    f"| `monoSize`, `uiSize` | {tokens['fonts']['monoSize']}, {tokens['fonts']['uiSize']} | (other apps'; not the island's) |",
    "",
    "The island draws its text in `fonts.ui` (Theme.font) and code, commands and keys in `fonts.mono` (Theme.monoFont).",
    "",
    "## Theme",
    "",
    "Colours with alpha are `#AARRGGBB`; durations in ms; easings are Qt's Easing types.",
    "",
    "| name | value |",
    "|---|---|",
]
# Qt's QEasingCurve::Type numbers, for the ones Theme uses
easings = {6: "OutCubic", 7: "InOutCubic", 10: "OutQuart", 11: "InOutQuart", 14: "OutQuint", 0: "Linear"}
lines += [f"| `{k}` | `{v}`" + (f" ({easings.get(v, '?')})" if k.endswith("Easing") else "") + " |" for k, v in t.items()]
s = tokens["settings"]


def value_at(tree, key):
    """The value at a key path like "island.hover.open", or None"""
    for w in key.split("."):
        tree = tree.get(w) if isinstance(tree, dict) else None
    return tree


layout = {
    "bar.left / center / right": " / ".join(json.dumps(s["bar"][z]) for z in ("left", "center", "right")),
    "bar.synth": s["bar"]["synth"],
    "clock.time / date / bar": f"`{s['clock']['time']}` / `{s['clock']['date']}` / `{s['clock']['bar']}`",
    "dock.sections, dock.items": json.dumps([s["dock"]["sections"], s["dock"]["items"]]),
    "dock (as shown: sections, else items, else the registry's groups)": tokens["dockSections"],
    "theme.source, theme.mode, theme.labels": json.dumps([s["theme"][k] for k in ("source", "mode", "labels")]),
    "island.opacity, island.radius, island.scale, island.separator, island.shadow": json.dumps([s["island"][k] for k in ("opacity", "radius", "scale", "separator", "shadow")]),
    "island.states": s["island"]["states"],
    "the modules' <name>.enable": json.dumps({k: value_at(s, k) for k in tokens["moduleEnables"]}),
    "notifications.history.group": value_at(s, "notifications.history.group"),
    "launcher.calculator, launcher.run, launcher.tab": json.dumps([value_at(s, k) for k in ("launcher.calculator", "launcher.run", "launcher.tab")]),
    "clipboard.onPick, clipboard.watch": json.dumps([value_at(s, k) for k in ("clipboard.onPick", "clipboard.watch")]),
    "lock.background, lock.clock": json.dumps([s["lock"]["background"], s["lock"]["clock"]]),
    "idle.dimOpacity": s["idle"]["dimOpacity"],
}
lines += [
    "",
    "## Settings that change the layout",
    "",
    "As this run had them (scenarios change some of them; their descriptions say which).",
    "",
    "| key | value |",
    "|---|---|",
]
lines += [f"| {k} | {v if isinstance(v, str) else json.dumps(v)} |" for k, v in layout.items()]
open(os.path.join(a.out, "tokens.md"), "w").write("\n".join(lines) + "\n")

# ---- coverage.md

cov = ["# Coverage", "", "Each visible branch of the views and the scenarios that show it.", "", "| view | branch | scenarios |", "|---|---|---|"]
for row in coverage["rows"]:
    where = ", ".join(row.get("scenarios", [])) or "not rendered: " + row.get("unreachable", "")
    cov.append(f"| {row['view']} | {row['branch']} | {where} |")
open(os.path.join(a.out, "coverage.md"), "w").write("\n".join(cov) + "\n")

# ---- README.md and index.html

notes = coverage["notes"]
readme = ["# myelin gallery", ""]
if a.draft:
    readme += ["**Draft**: rendered offscreen with the software renderer (no transparency, no rounded image clipping, other fonts). Not for design work.", ""]
readme += notes + ["", "Files: `index.html` (all images), `tokens.md` (sizes, colours, fonts, timings), `coverage.md` (what each view can show and where it is)."]
open(os.path.join(a.out, "README.md"), "w").write("\n".join(readme) + "\n")

states = []
for sh in shots:
    if sh["state"] not in states:
        states.append(sh["state"])


def md_inline(text):
    out = html.escape(text)
    parts = out.split("`")
    return "".join(f"<code>{p}</code>" if i % 2 else p for i, p in enumerate(parts))


h = [
    "<!doctype html><html lang=en><head><meta charset=utf-8>",
    "<meta name=viewport content='width=device-width, initial-scale=1'>",
    "<title>myelin gallery</title><style>",
    ":root{color-scheme:dark;--bg:#101118;--fg:#e6e8ee;--dim:#a5b6cf;--line:#2a2d3a;--accent:#8aa2ff}",
    "body{margin:0;padding:24px;background:var(--bg);color:var(--fg);font:14px/1.5 system-ui,sans-serif}",
    "h1{margin:0 0 8px}h2{margin:40px 0 12px;border-bottom:1px solid var(--line);padding-bottom:4px}",
    "nav a{color:var(--accent);margin-right:12px}p,li{color:var(--dim);max-width:900px}",
    ".grid{display:flex;flex-wrap:wrap;gap:20px;align-items:flex-start}",
    "figure{margin:0;padding:12px;background:#181a23;border:1px solid var(--line);border-radius:10px;max-width:100%}",
    "figure img{display:block;max-width:100%;height:auto;background:repeating-conic-gradient(#20222c 0 25%,#1a1c25 0 50%) 0 0/16px 16px}",
    "figcaption{margin-top:8px;max-width:960px}figcaption b{font-family:monospace;color:var(--fg)}",
    "figcaption span{display:block;color:var(--dim)}.bad{color:#ff6b7a}.draft{color:#f1d8a5;font-weight:bold}",
    "</style></head><body>",
    "<h1>myelin gallery</h1>",
]
if a.draft:
    h.append("<p class=draft>Draft: rendered offscreen with the software renderer (no transparency, no rounded image clipping, other fonts). Not for design work.</p>")
h += [f"<p>{md_inline(n)}</p>" for n in notes if n]
h.append("<p><a href=tokens.md>tokens.md</a> · <a href=coverage.md>coverage.md</a> · <a href=README.md>README.md</a></p>")
h.append("<nav>" + "".join(f"<a href='#{st}'>{st}</a>" for st in states) + "</nav>")
for st in states:
    h.append(f"<h2 id='{st}'>{st}</h2><div class=grid>")
    for sh in [x for x in shots if x["state"] == st]:
        cap = f"<b>{html.escape(sh['name'])}</b><span>{md_inline(sh['desc'])}</span>"
        if not sh["ok"]:
            h.append(f"<figure><p class=bad>missing</p><figcaption>{cap}</figcaption></figure>")
            continue
        w, hh = sh["w"] / scale, sh["h"] / scale
        h.append(f"<figure style='width:{min(w, 960):.0f}px'><a href='{sh['rel']}'><img src='{sh['rel']}' width={w:.0f} height={hh:.0f} loading=lazy alt=''></a><figcaption>{cap}</figcaption></figure>")
    h.append("</div>")
h.append("</body></html>")
open(os.path.join(a.out, "index.html"), "w").write("\n".join(h) + "\n")

print(f"gallery: {sum(1 for s in shots if s['ok'])} of {len(names)} scenarios rendered")
for n in sorted(missing):
    if not a.partial:
        problems.append(f"{n}: not run")
if problems:
    print("gallery: problems (no zip written):", file=sys.stderr)
    for p in problems:
        print("  " + p, file=sys.stderr)
    sys.exit(1)

# Only a complete run becomes the deliverable
if a.zip and not a.draft and not a.partial:
    base = os.path.basename(os.path.normpath(a.out))
    with zipfile.ZipFile(a.zip, "w", zipfile.ZIP_DEFLATED) as z:
        for root, dirs, files in os.walk(a.out):
            dirs.sort()
            for f in sorted(files):
                p = os.path.join(root, f)
                z.write(p, os.path.join(base, os.path.relpath(p, a.out)))
