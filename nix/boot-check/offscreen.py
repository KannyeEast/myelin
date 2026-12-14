#!/usr/bin/env python3
"""A copy of an installed shell (share/myelin) that runs offscreen: every
PanelWindow becomes a FloatingWindow, without its layer-shell lines (anchors,
exclusionMode, WlrLayershell.*, mask), which only a Wayland compositor takes.
The number of files swapped is checked, so a window added or moved shows
here instead of booting a shell that is not the real one.

Usage: offscreen.py <shell dir> <out dir> <files>
  <files>: how many files have a PanelWindow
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


def main():
    src, out, want = sys.argv[1], sys.argv[2], int(sys.argv[3])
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
            if "PanelWindow" in text:
                sys.exit(f"offscreen: {os.path.relpath(path, out)} still names PanelWindow")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
            swapped.append(os.path.relpath(path, out))
    if len(swapped) != want:
        sys.exit(f"offscreen: {len(swapped)} files with a PanelWindow, not {want}: {', '.join(sorted(swapped))}")


if __name__ == "__main__":
    main()
