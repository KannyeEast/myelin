#!/usr/bin/env python3
"""The shell's module list: shell/generated/Modules.qml, from shell/modules/*/Module.qml.

Quickshell makes a folder an importable module (qs.modules.<name>, its
singletons, hot reload) only when some scanned file imports it, so the modules
are listed in one generated file that imports each. This script writes that
file and checks the rules the module folders follow (the static part of the
flake check modules-valid):

- a module is a folder shell/modules/<name> with name [a-z][a-z0-9_]* and a
  Module.qml whose root object is a ModuleSpec with `name: "<name>"`;
- a Module.qml imports only QtQuick, Quickshell and qs.registry (the settings
  check loads the manifests without the modules' services);
- a module imports another module only if its manifest lists it in `needs`;
- `deps` names entries of the dependency table (packaging/deps.json);
- no two modules have a singleton of the same name;
- only shell/generated/ imports qs.modules.*: every other file outside
  shell/modules/ is refused, except the lines of the allowlist
  (coupled.txt beside this script: `<path in shell/> qs.modules.<name>`),
  which only shrinks: an entry that no longer matches is a problem too.

Plain python3, no other inputs: any packaging can run it.

Usage:
  gen.py [--deps FILE] [--allow FILE] SHELL           check, then write the list
  gen.py --valid [--deps FILE] [--allow FILE] SHELL   only check
  gen.py --current SHELL                              is the written list current?
"""

import argparse
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join("generated", "Modules.qml")
NAME = re.compile(r"[a-z][a-z0-9_]*\Z")
MANIFEST_IMPORTS = {"QtQuick", "Quickshell", "qs.registry"}
# `import X`, `import X 1.0`, `import X as Y`; `import "dir"`; JS `.import`
IMPORT = re.compile(r'^[ \t]*\.?import[ \t]+(?:"([^"]*)"|([A-Za-z_][\w.]*))', re.M)


def problem(problems, path, text):
    problems.append(f"{path}: {text}")


def strip(text):
    """The text with comments and string contents blanked (same length)."""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append(re.sub(r"[^\n]", " ", text[i:j]))
            i = j
        elif c in "\"'`":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            out.append(c + " " * (min(j, n) - i - 1) + (c if j < n else ""))
            i = j + 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def imports(text):
    """The imports of a QML or JS file: (quoted path, module name) pairs."""
    code = strip(text)
    found = []
    for m in IMPORT.finditer(code):
        # The match ran on the stripped text: take the quoted path from the
        # original at the same place
        line_end = text.find("\n", m.start())
        line = text[m.start() : len(text) if line_end < 0 else line_end]
        q = re.match(r'[ \t]*\.?import[ \t]+"([^"]*)"', line)
        found.append((q.group(1), None) if q else (None, m.group(2)))
    return found


def registry_alias(text):
    """The qualifier of `import qs.registry as X`, or None."""
    m = re.search(r"^[ \t]*import[ \t]+qs\.registry(?:[ \t]+[\d.]+)?[ \t]+as[ \t]+([A-Z]\w*)", strip(text), re.M)
    return m.group(1) if m else None


def top_level(text):
    """The root object's type and its own text (nested objects left out), as
    (stripped, original) at the same positions."""
    code = strip(text)
    m = re.search(r"^\s*([A-Z][\w.]*)\s*\{", code, re.M)
    if not m:
        return None, ("", "")
    depth, keep = 0, []
    for i in range(m.end() - 1, len(code)):
        c = code[i]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                break
        elif depth == 1:
            keep.append(i)
    return m.group(1), ("".join(code[i] for i in keep), "".join(text[i] for i in keep))


def strings_of(own, prop):
    """The string literals (double or single quoted) of `prop: [...]` (or
    `prop: "x"`) in the root's own text; None when it doesn't set prop.
    Comments never count."""
    code, text = own
    m = re.search(r"\b" + prop + r"\s*:\s*(\[[^\]]*\]|\"[^\"]*\"|'[^']*')", code)
    if not m:
        return None
    # The literals' places in the stripped text, their contents from the original
    base = m.start(1)
    return [
        text[base + q.start() + 1 : base + q.end() - 1]
        for q in re.finditer(r'"[^"\n]*"|\'[^\'\n]*\'', code[base : m.end(1)])
    ]


def qml_files(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        for f in sorted(filenames):
            if f.endswith((".qml", ".js")):
                yield os.path.join(dirpath, f)


def module_of_import(shell, file, quoted, name):
    """The module a file's import reaches, or None."""
    if name is not None:
        if name == "qs.modules" or name.startswith("qs.modules."):
            parts = name.split(".")
            return parts[2] if len(parts) > 2 else ""
        return None
    target = os.path.normpath(os.path.join(os.path.dirname(file), quoted))
    rel = os.path.relpath(target, shell).split(os.sep)
    if rel[0] == "modules":
        return rel[1] if len(rel) > 1 else ""
    return None


def read_allowlist(path):
    entries = []
    if not os.path.exists(path):
        return entries
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            line = line.split("#", 1)[0].strip()
            if line:
                parts = line.split()
                entries.append((n, parts[0], parts[1] if len(parts) > 1 else ""))
    return entries


def read_deps(path):
    with open(path, encoding="utf-8") as f:
        return {d["id"] for d in json.load(f)["deps"]}


def list_modules(shell):
    """The modules (sorted folder names, each with a Module.qml) and the
    problems of what else modules/ holds."""
    problems, modules = [], []
    mods_dir = os.path.join(shell, "modules")
    if os.path.isdir(mods_dir):
        for entry in sorted(os.listdir(mods_dir)):
            path = os.path.join(mods_dir, entry)
            rel = f"modules/{entry}"
            if entry.startswith("."):
                continue
            if not os.path.isdir(path):
                problem(problems, rel, "only module folders belong in modules/")
                continue
            if not NAME.match(entry):
                problem(problems, rel, "a module's folder name is [a-z][a-z0-9_]* (it is its id)")
                continue
            if not os.path.isfile(os.path.join(path, "Module.qml")):
                problem(problems, rel, "no Module.qml (every module folder has its manifest)")
                continue
            modules.append(entry)
    return modules, problems


def scan(shell, deps_path, allow_path):
    """The modules (sorted folder names with a Module.qml) and the problems."""
    mods_dir = os.path.join(shell, "modules")
    modules, problems = list_modules(shell)
    manifests = {}
    for m in modules:
        with open(os.path.join(mods_dir, m, "Module.qml"), encoding="utf-8") as f:
            manifests[m] = f.read()

    try:
        known_deps = read_deps(deps_path)
    except (OSError, ValueError, KeyError, TypeError) as e:
        known_deps = None
        problem(problems, deps_path, f"can't read the dependency table ({e})")

    needs = {}
    for m in modules:
        rel = f"modules/{m}/Module.qml"
        text = manifests[m]
        for quoted, name in imports(text):
            if quoted is not None:
                problem(problems, rel, f'imports "{quoted}"; a manifest imports only {", ".join(sorted(MANIFEST_IMPORTS))}')
            elif name not in MANIFEST_IMPORTS:
                problem(problems, rel, f"imports {name}; a manifest imports only {', '.join(sorted(MANIFEST_IMPORTS))}")
        root, own = top_level(text)
        alias = registry_alias(text)
        if root not in ["ModuleSpec"] + ([f"{alias}.ModuleSpec"] if alias else []):
            problem(problems, rel, f"the root object is {root or 'missing'}, not ModuleSpec")
        name = strings_of(own, "name")
        if name is None or len(name) != 1:
            problem(problems, rel, f'no name: "{m}" (a string literal, the folder\'s name)')
        elif name[0] != m:
            problem(problems, rel, f'name "{name[0]}" is not its folder\'s name "{m}"')
        needs[m] = strings_of(own, "needs") or []
        for other in needs[m]:
            if other not in modules:
                problem(problems, rel, f'needs "{other}", which is no module')
        for dep in strings_of(own, "deps") or []:
            if known_deps is not None and dep not in known_deps:
                problem(problems, rel, f'deps names "{dep}", which is not in the dependency table')

    # Singletons: one name each across the modules
    singletons = {}
    for m in modules:
        for file in qml_files(os.path.join(mods_dir, m)):
            if file.endswith(".qml"):
                with open(file, encoding="utf-8") as f:
                    if re.search(r"^\s*pragma\s+Singleton\b", f.read(), re.M):
                        singletons.setdefault(os.path.basename(file)[:-4], []).append(m)
    for s, owners in sorted(singletons.items()):
        if len(owners) > 1:
            problem(problems, "modules", f"singleton {s} is in more than one module: {', '.join(owners)}")

    # Who imports which module
    allow = read_allowlist(allow_path)
    used = set()
    for file in qml_files(shell):
        rel = os.path.relpath(file, shell)
        top = rel.split(os.sep)[0]
        if top == "generated":
            continue
        own = rel.split(os.sep)[1] if top == "modules" and os.sep in rel else None
        with open(file, encoding="utf-8") as f:
            text = f.read()
        for quoted, name in imports(text):
            target = module_of_import(shell, file, quoted, name)
            if target is None:
                continue
            what = f"qs.modules.{target}" if target else "qs.modules"
            if own is not None:
                if target != own and target not in needs.get(own, []):
                    problem(problems, rel, f"imports {what}, which modules/{own}/Module.qml doesn't list in needs")
                continue
            hit = [e for e in allow if e[1] == rel and e[2] == what]
            if hit:
                used.update(e[0] for e in hit)
            else:
                problem(problems, rel, f"imports {what}; only generated/ imports modules (the layers below never do)")
    for n, path, what in allow:
        if n not in used:
            problem(problems, f"{os.path.basename(allow_path)}:{n}", f"{path} no longer imports {what}: remove the entry")

    return modules, problems


def render(modules):
    lines = [
        "// Generated by nix/modules/gen.py from shell/modules/*/Module.qml; do not",
        "// edit. After adding or removing a module: nix run .#update-modules (or",
        "// python3 nix/modules/gen.py shell).",
        "pragma Singleton",
        "",
        "import QtQuick",
        "import Quickshell",
        "",
        "import qs.registry",
    ]
    lines += [f"import qs.modules.{m} as M_{m}" for m in modules]
    lines += [
        "",
        "// Every module's manifest, in folder order (the order means nothing: the",
        "// dock, the bar and the peeks have their own)",
        "Singleton {",
    ]
    if modules:
        lines.append("    readonly property list<ModuleSpec> all: [")
        lines += [f"        M_{m}.Module {{}}" + ("," if i < len(modules) - 1 else "") for i, m in enumerate(modules)]
        lines.append("    ]")
    else:
        lines.append("    readonly property list<ModuleSpec> all: []")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_atomic(path, text):
    """Writes through a temp file in the same folder and a rename, so a
    running shell's hot reload never reads half a file; an unchanged file is
    left alone (no reload)."""
    try:
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                return False
    except OSError:
        pass
    folder = os.path.dirname(path)
    os.makedirs(folder, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".Modules.", suffix=".tmp", dir=folder)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise
    return True


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--valid", action="store_true", help="only check the rules")
    mode.add_argument("--current", action="store_true", help="only compare the written list with a fresh one")
    ap.add_argument("--deps", default=os.path.normpath(os.path.join(HERE, "..", "..", "packaging", "deps.json")))
    ap.add_argument("--allow", default=os.path.join(HERE, "coupled.txt"))
    ap.add_argument("shell")
    args = ap.parse_args()
    shell = os.path.abspath(args.shell)
    out = os.path.join(shell, OUT)

    if args.current:
        modules, _ = list_modules(shell)
        try:
            with open(out, encoding="utf-8") as f:
                current = f.read() == render(modules)
        except OSError:
            current = False
        if not current:
            print(f"modules: shell/{OUT} is stale: run nix run .#update-modules", file=sys.stderr)
            return 1
        return 0

    modules, problems = scan(shell, args.deps, args.allow)
    for p in problems:
        print(f"modules: {p}", file=sys.stderr)
    if problems:
        return 1
    if not args.valid:
        wrote = write_atomic(out, render(modules))
        print(f"{'Wrote' if wrote else 'Unchanged:'} shell/{OUT} ({len(modules)} modules).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
