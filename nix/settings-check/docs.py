#!/usr/bin/env python3
"""Writes README.md's settings key reference from the Keys: every key's
description is its Key's `doc` (shell/registry/CoreSettings.qml, the
modules' manifests), the defaults are Settings.defaults. Nothing else
holds them.

The Keys are read by running them: quickshell loads the same light config
as the Nix settings check (config.sh: Settings, the registry and the
modules' manifests) with docs.qml as its shell.qml, offscreen, and writes
them as JSON. Run, not parsed: a default can be a binding (bar.left reads
the bar parts' registry) and a doc a joined string, which only QML reads
right.

README.md holds the reference in blocks between marker lines:
  <!-- keys: island -->  ...  <!-- keys: end -->
  the bullets of every core key whose first word is listed (several words
  may share a block), in the Keys' order: "- `key`: " and its doc;
  <!-- keys: modules -->  ...  <!-- keys: end -->
  every module's keys, a "#### <module>" heading over each module's
  bullets (folder order), so adding or removing a module needs no edit of
  the README's own text;
  <!-- keys: defaults -->  ...  <!-- keys: end -->
  every default as one JSON object.
The text between the blocks (headings, notes about a group) is the README's
own. Every first word of a core key needs exactly one block, and the
modules block is there once; every key needs a doc and a label (the
settings page's name for it). A module's derived <name>.enable has both
from Settings (Settings.entries), so its line is written like any other.

Usage:
  docs.py [--quickshell CMD] [--shell DIR] [--readme FILE]           write
  docs.py --check [--quickshell CMD] [--shell DIR] [--readme FILE]   current?
  --dump FILE   read the keys from FILE (docs.qml's JSON) instead of running
                quickshell; --save-dump FILE keeps the JSON a run wrote
Defaults: quickshell on PATH, the repo's shell/ and README.md.
"""

import argparse
import difflib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import textwrap

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
WIDTH = 100
BEGIN = re.compile(r"^<!-- keys: (.+?) -->$")
END = "<!-- keys: end -->"


def fail(lines):
    for line in lines:
        print(f"settings docs: {line}", file=sys.stderr)
    sys.exit(1)


def run_keys(quickshell, shell):
    """docs.qml's JSON, from quickshell over the light config of `shell`"""
    tmp = tempfile.mkdtemp(prefix="myelin-docs.")
    try:
        cfg = os.path.join(tmp, "cfg")
        subprocess.run(["sh", os.path.join(HERE, "config.sh"), shell, cfg], check=True)
        shutil.copy(os.path.join(HERE, "docs.qml"), os.path.join(cfg, "shell.qml"))
        env = dict(os.environ)
        dirs = {}
        for name in ["HOME", "XDG_CONFIG_HOME", "XDG_CONFIG_DIRS", "XDG_STATE_HOME", "XDG_CACHE_HOME",
                     "XDG_DATA_HOME", "XDG_RUNTIME_DIR"]:
            dirs[name] = os.path.join(tmp, name.lower())
            os.makedirs(dirs[name], mode=0o700)
        out = os.path.join(tmp, "keys.json")
        env.update(dirs, QT_QPA_PLATFORM="offscreen", LC_ALL="C.UTF-8", MYELIN_SETTINGS_DOCS=out)
        try:
            p = subprocess.run(shlex.split(quickshell) + ["-p", cfg], env=env, timeout=60,
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            log, status = p.stdout, p.returncode
        except subprocess.TimeoutExpired as e:
            log, status = (e.stdout or b"").decode(errors="replace"), "timeout"
        try:
            with open(out) as f:
                return json.load(f)
        except (OSError, ValueError):
            fail([f"quickshell wrote no keys (exit {status}):"] + log.splitlines())
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def keys_of(dump):
    """Every key in order ({key, doc, module}): Settings.entries, the core's
    keys, then each module's with its derived <name>.enable first; problems"""
    problems = [f"the keys break the settings rules (the settings check names it too): {p}"
                for p in dump["problems"]]
    out = []
    for k in dump["entries"]:
        doc = k["doc"].strip()
        if not doc:
            problems.append(f"key {k['key']} has no doc (its Key's `doc`: what it does)")
        if not k["label"].strip():
            problems.append(f"key {k['key']} has no label (its Key's `label`: the settings page's name for it)")
        default = dump["defaults"]
        for w in k["key"].split("."):
            default = default.get(w) if isinstance(default, dict) else None
        if isinstance(default, (int, float)) and not isinstance(default, bool) and not k["integer"] and not k["step"] > 0:
            problems.append(f"key {k['key']} is a number without `integer` or `step` (the settings page's stepper moves by it)")
        out.append({"key": k["key"], "doc": doc, "module": k["module"]})
    return out, problems


def bullet(key, doc):
    """The Markdown list item of one key: the doc's first line wrapped,
    its other lines (a code block) kept, all under the item"""
    first, *rest = doc.split("\n")
    text = f"`{key}`: {first}"
    for width in range(WIDTH, WIDTH - 20, -1):
        lines = textwrap.wrap(text, width, initial_indent="- ", subsequent_indent="  ",
                              break_long_words=False, break_on_hyphens=False)
        # A wrapped line that starts like a list item would start one
        if not any(re.match(r"^([-+*]|\d+[.)])(\s|$)", l.strip()) for l in lines[1:]):
            break
    return lines + [("  " + l) if l else "" for l in rest]


def inline(v):
    if isinstance(v, dict):
        return "{ " + ", ".join(f"{json.dumps(k)}: {inline(x)}" for k, x in v.items()) + " }" if v else "{}"
    if isinstance(v, list):
        return "[" + ", ".join(inline(x) for x in v) + "]"
    return json.dumps(v, ensure_ascii=False)


def render(v, ind, lead=0):
    """`v` as JSON lines, the first without indent: one line when it fits
    (`lead`: what stands before it on the first line, past the indent),
    else one item or entry per line, short ones packed together"""
    one = inline(v)
    if ind + lead + len(one) + 1 <= WIDTH or not isinstance(v, (dict, list)) or not v:
        return [one]
    pad = " " * (ind + 2)
    items = [(f"{json.dumps(k)}: ", x) for k, x in v.items()] if isinstance(v, dict) else [("", x) for x in v]
    lines, cur = [], ""
    for i, (head, x) in enumerate(items):
        comma = "," if i < len(items) - 1 else ""
        sub = render(x, ind + 2, len(head))
        if len(sub) > 1:
            if cur:
                lines.append(pad + cur)
                cur = ""
            lines += [pad + head + sub[0]] + sub[1:-1] + [sub[-1] + comma]
            continue
        piece = head + sub[0] + comma
        if cur and len(pad) + len(cur) + 1 + len(piece) <= WIDTH:
            cur += " " + piece
        else:
            if cur:
                lines.append(pad + cur)
            cur = piece
    if cur:
        lines.append(pad + cur)
    close = "}" if isinstance(v, dict) else "]"
    return ["{" if isinstance(v, dict) else "["] + lines + [" " * ind + close]


def defaults_json(dump):
    return ["```json"] + render(dump["defaults"], 0) + ["```"]


def build(readme, dump):
    keys, problems = keys_of(dump)
    groups = {}
    for k in keys:
        if not k["module"]:
            groups.setdefault(k["key"].split(".")[0], []).append(k)
    out, claimed, block, defaults, modules = [], {}, None, 0, 0
    for n, line in enumerate(readme.split("\n"), 1):
        m = BEGIN.match(line)
        if block is not None:
            if line == END:
                out += block + [line]
                block = None
            elif m:
                problems.append(f"README.md:{n}: a block starts inside another")
            continue
        out.append(line)
        if line == END:
            problems.append(f"README.md:{n}: {END} without a block")
        if not m:
            continue
        words = m.group(1).split()
        if words == ["defaults"]:
            defaults += 1
            block = defaults_json(dump)
            continue
        if words == ["modules"]:
            modules += 1
            block = []
            for name in dump["modules"]:
                mine = [k for k in keys if k["module"] == name]
                if mine:
                    block += ([""] if block else []) + [f"#### {name}", ""]
                    for k in mine:
                        block += bullet(k["key"], k["doc"])
            continue
        block = []
        for w in words:
            if w in claimed:
                problems.append(f"README.md:{n}: {w} has a block already (line {claimed[w]})")
            elif w not in groups:
                problems.append(f"README.md:{n}: no key starts with {w}")
            else:
                claimed[w] = n
                for k in groups[w]:
                    block += bullet(k["key"], k["doc"])
    if block is not None:
        problems.append(f"a block has no {END}")
    for w in groups:
        if w not in claimed:
            problems.append(f"the keys {w}.* have no block in README.md: add <!-- keys: {w} --> and {END} "
                            "where they belong")
    if defaults != 1:
        problems.append(f"README.md needs one <!-- keys: defaults --> block, not {defaults}")
    if modules != 1:
        problems.append(f"README.md needs one <!-- keys: modules --> block, not {modules}")
    return "\n".join(out), problems


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--quickshell", default="quickshell")
    ap.add_argument("--shell", default=os.path.join(ROOT, "shell"))
    ap.add_argument("--readme", default=os.path.join(ROOT, "README.md"))
    ap.add_argument("--dump")
    ap.add_argument("--save-dump")
    a = ap.parse_args()
    if a.dump:
        with open(a.dump) as f:
            dump = json.load(f)
    else:
        dump = run_keys(a.quickshell, a.shell)
    if a.save_dump:
        with open(a.save_dump, "w") as f:
            json.dump(dump, f, indent=1)
    with open(a.readme) as f:
        old = f.read()
    new, problems = build(old, dump)
    if problems:
        fail(problems)
    if a.check:
        if new != old:
            sys.stderr.writelines(difflib.unified_diff(old.splitlines(True), new.splitlines(True),
                                                       a.readme, "generated"))
            fail(["README.md's key reference is not what the Keys say: nix run .#update-settings-docs"
                  " (or python3 nix/settings-check/docs.py)"])
        return
    if new != old:
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(a.readme)))
        with os.fdopen(fd, "w") as f:
            f.write(new)
        os.chmod(tmp, os.stat(a.readme).st_mode & 0o777)
        os.replace(tmp, a.readme)
        print(f"wrote {a.readme}")


if __name__ == "__main__":
    main()
