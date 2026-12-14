#!/usr/bin/env python3
"""A copy of an installed shell (share/myelin) that runs offscreen: every
PanelWindow becomes a FloatingWindow, without its layer-shell lines (anchors,
exclusionMode, WlrLayershell.*, mask), which only a Wayland compositor takes.
Afterwards no file of the copy may name PanelWindow outside a comment (a
window written in a form the swap misses fails here instead of booting a
shell that is not the real one), and at least one file must have been
swapped.

Usage: offscreen.py <shell dir> <out dir>
"""

import os
import re
import shutil
import sys


def drop_block(text, start):
    """The text without the property `start` and its { ... } block."""
    i = text.index(start)
    depth = 0
    for k in range(text.index("{", i), len(text)):
        if text[k] == "{":
            depth += 1
        elif text[k] == "}":
            depth -= 1
            if depth == 0:
                return text[:i] + text[k + 1 :]
    raise ValueError(f"no end of {start}")


def code(text):
    """The text without its comments (// to the end of the line, /* ... */)."""
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def main():
    src, out = sys.argv[1], sys.argv[2]
    shutil.copytree(src, out)
    swapped = []
    for root, dirs, files in os.walk(out):
        os.chmod(root, 0o755)
        for f in files:
            path = os.path.join(root, f)
            os.chmod(path, 0o644)
            if not f.endswith(".qml"):
                continue
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
            if "PanelWindow {" not in text:
                continue
            text = text.replace("PanelWindow {", "FloatingWindow {")
            text = re.sub(r"\n[ \t]*anchors\.(top|bottom|left|right): (true|false)[ \t]*(?=\n)", "", text)
            text = re.sub(r"\n[ \t]*exclusionMode: [^\n]*", "", text)
            text = re.sub(r"\n[ \t]*WlrLayershell\.[^\n]*", "", text)
            while "mask: Region {" in text:
                text = drop_block(text, "mask: Region {")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
            swapped.append(os.path.relpath(path, out))
    left = []
    for root, dirs, files in os.walk(out):
        for f in files:
            if f.endswith(".qml"):
                with open(os.path.join(root, f), encoding="utf-8") as fh:
                    if re.search(r"\bPanelWindow\b", code(fh.read())):
                        left.append(os.path.relpath(os.path.join(root, f), out))
    if left:
        sys.exit(f"offscreen: still naming PanelWindow: {', '.join(sorted(left))}")
    if not swapped:
        sys.exit("offscreen: no file with a PanelWindow")


if __name__ == "__main__":
    main()
