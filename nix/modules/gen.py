#!/usr/bin/env python3
"""The shell's module list, module panels, module bar parts and module
runtimes: shell/generated/Modules.qml, Panels.qml, PartViews.qml and
Mains.qml, from shell/modules/*/.

Quickshell makes a folder an importable module (qs.modules.<name>, its
singletons, hot reload) only when some scanned file imports it, so the modules
are listed in one generated file that imports each: Modules.qml, a singleton
holding every manifest. Panels.qml holds a typed instance of each module
panel's view (`M_<module>.<View> { viewId }`, from the PanelSpec's `name` and
`view`), which IslandBody places next to the core's views, in a Repeater
whose model is 1 while `<module>.enable` is true and 0 otherwise (the view
exists only while its module is on). Panels.qml must
never be a singleton: Qt compiles every singleton of a folder it imports, so
Settings (which imports generated/) would compile every module's views, also
in the settings check, which has only Modules.qml of generated/.
PartViews.qml holds a Component of each module bar part
(`M_<module>.<Part> {}`, from the BarPartSpec's `name` and `part`) under its
name in `parts`, null while `<module>.enable` is false (a known name that
takes no room); BarView loads a part from there when the core has none of
that name. It is a plain QtObject, not a singleton either. Mains.qml
holds each module's Main.qml (found by its file: a `Scope` with the module's
IPC handlers, Connections and its own windows) in a LazyLoader that is active
while `<module>.enable` is true; shell.qml places it, never a singleton
either.

This script writes the four files and checks the rules the module folders
follow (the static part of the flake check modules-valid):

- shell/lib/ (the small libraries every layer may use) imports only
  QtQuick, QtQml, Quickshell and their submodules: no qs.* module, no
  quoted path;
- a module is a folder shell/modules/<name> with name [a-z][a-z0-9_]* and a
  Module.qml whose root object is a ModuleSpec with `name: "<name>"`;
- a Module.qml imports only QtQuick, Quickshell and qs.registry (the settings
  check loads the manifests without the modules' services);
- a module imports another module only if its manifest lists it in `needs`;
- `deps` names entries of the dependency table (packaging/deps.json);
- no two modules have a singleton of the same name;
- a panel (PanelSpec) has a string literal `name`, no core view's id or
  mode (registry/Views.qml: `id:` literals and `fixed`) and no other panel's, and `view:
  Qt.resolvedUrl("<Name>.qml")` (a string literal) of a file beside the
  manifest;
- a peek kind (PeekSpec) that sets `content` sets it the same way;
- a bar part (BarPartSpec) has a string literal `name`, no core part's
  (the `name: "<x>"` literals of registry/BarParts.qml) and no other module
  part's, and `part: Qt.resolvedUrl("<Name>.qml")` (a string literal) of a
  file beside the manifest;
- only shell/generated/ imports qs.modules.*: every other file outside
  shell/modules/ is refused, except the lines of the allowlist
  (coupled.txt beside this script: `<path in shell/> qs.modules.<name>`),
  which only shrinks: an entry that no longer matches is a problem too;
- a Main.qml's root object is a Scope (also under Quickshell's qualifier)
  and it is no singleton;
- every IpcHandler (also under a qualifier) in shell/ outside generated/ has
  a string literal `target:`, no two have the same one (the modules' and the
  core's alike: Quickshell only warns at run time and the second one does
  nothing), and in a module only Main.qml has one (its singletons and the
  rest can live while the module is off; its panel views can't).

A module's gallery/ folder (its gallery fixtures, which replace its files of
the same name only in the gallery's copy, nix/gallery/patch.py) is left out
of every scan and rule.

Plain python3, no other inputs: any packaging can run it.

Usage:
  gen.py [--deps FILE] [--allow FILE] SHELL           check, then write the files
  gen.py --valid [--deps FILE] [--allow FILE] SHELL   only check
  gen.py --current SHELL                              are the written files current?
"""

import argparse
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join("generated", "Modules.qml")
PANELS_OUT = os.path.join("generated", "Panels.qml")
PARTS_OUT = os.path.join("generated", "PartViews.qml")
MAINS_OUT = os.path.join("generated", "Mains.qml")
VIEWS = os.path.join("registry", "Views.qml")
BAR_PARTS = os.path.join("registry", "BarParts.qml")
NAME = re.compile(r"[a-z][a-z0-9_]*\Z")
MANIFEST_IMPORTS = {"QtQuick", "Quickshell", "qs.registry"}
# What shell/lib/ may import (README, "Controls and patterns")
LIB_IMPORTS = re.compile(r"(QtQuick|QtQml|Quickshell)(\.|\Z)")
# `import X`, `import X 1.0`, `import X as Y`; `import "dir"`; JS `.import`
IMPORT = re.compile(r'^[ \t]*\.?import[ \t]+(?:"([^"]*)"|([A-Za-z_][\w.]*))', re.M)
# A string literal, double or single quoted, on one line
QUOTED = r"(\"[^\"\n]*\"|'[^'\n]*')"


def problem(problems, path, text):
    problems.append(f"{path}: {text}")


def strip(text):
    """The text with comments, string contents and regular expression literals
    blanked (same length, newlines kept). A '...' or "..." string ends at the
    end of its line at the latest; a `/` opens a regular expression where a
    value starts (after one of ( , = > : [ ! & | ? ; { } or `return`, or at the
    start), up to the next unescaped `/` outside [...] on its line."""
    out = []
    i, n = 0, len(text)
    # The last character of code (no space) and the word it ends, if any
    last, word = "", ""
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
            while j < n and text[j] != c and (c == "`" or text[j] != "\n"):
                j += 2 if text[j] == "\\" else 1
            j = min(j, n)
            closed = j < n and text[j] == c
            out.append(c + re.sub(r"[^\n]", " ", text[i + 1 : j]) + (c if closed else ""))
            i = j + 1 if closed else j
            last, word = c, ""
        elif c == "/" and (last in ("", "(", ",", "=", ">", ":", "[", "!", "&", "|", "?", ";", "{", "}") or word == "return"):
            j, in_class = i + 1, False
            while j < n and text[j] != "\n":
                if text[j] == "\\":
                    j += 2
                    continue
                if in_class:
                    in_class = text[j] != "]"
                elif text[j] == "[":
                    in_class = True
                elif text[j] == "/":
                    break
                j += 1
            if j < n and text[j] == "/":
                out.append("/" + re.sub(r"[^\n]", " ", text[i + 1 : j]) + "/")
                i = j + 1
                last, word = "/", ""
            else:
                out.append(c)
                i += 1
                last, word = c, ""
        else:
            out.append(c)
            i += 1
            if not c.isspace():
                if c.isalnum() or c in "_$":
                    word = word + c if i >= 2 and (text[i - 2].isalnum() or text[i - 2] in "_$") else c
                else:
                    word = ""
                last = c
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


def alias_of(text, module):
    """The qualifier of `import <module> as X`, or None."""
    m = re.search(
        r"^[ \t]*import[ \t]+" + re.escape(module) + r"(?:[ \t]+[\d.]+)?[ \t]+as[ \t]+([A-Z]\w*)", strip(text), re.M
    )
    return m.group(1) if m else None


def is_singleton(text):
    """Whether a QML file says `pragma Singleton`."""
    return re.search(r"^\s*pragma\s+Singleton\b", strip(text), re.M) is not None


def own_text(code, text, brace):
    """The own text of the object whose body opens at `brace` (nested objects
    left out), as (stripped, original) at the same positions."""
    depth, keep = 0, []
    for i in range(brace, len(code)):
        c = code[i]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                break
        elif depth == 1:
            keep.append(i)
    return "".join(code[i] for i in keep), "".join(text[i] for i in keep)


def top_level(text):
    """The root object's type and its own text (nested objects left out), as
    (stripped, original) at the same positions."""
    code = strip(text)
    m = re.search(r"^\s*([A-Z][\w.]*)\s*\{", code, re.M)
    if not m:
        return None, ("", "")
    return m.group(1), own_text(code, text, m.end() - 1)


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


def literal_at(own, pattern):
    """The string literal that `pattern`'s group 1 matches (quotes included)
    in an own text, without its quotes; None when it doesn't match."""
    code, text = own
    m = re.search(pattern, code)
    return None if not m else text[m.start(1) + 1 : m.end(1) - 1]


def specs(text, kind):
    """The objects of type `kind` (PanelSpec, PeekSpec) of a manifest (also
    under the registry's qualifier), each its own text, in the order
    written."""
    code = strip(text)
    alias = alias_of(text, "qs.registry")
    names = kind if not alias else f"(?:{re.escape(alias)}\\.)?{kind}"
    return [own_text(code, text, m.end() - 1) for m in re.finditer(r"(?<![\w.])" + names + r"\s*\{", code)]


def file_url(own, prop, what, shell, m, rel, problems):
    """The file a spec's `prop: Qt.resolvedUrl("<Name>.qml")` names (a
    string literal, a file beside the manifest), or None with a problem
    (`what`: the spec, for the text); None and no problem when `prop` is not
    set."""
    url = literal_at(own, r"\b" + prop + r"\s*:\s*Qt\.resolvedUrl\(\s*" + QUOTED + r"\s*\)")
    if url is None:
        if re.search(r"\b" + prop + r"\s*:", own[0]):
            problem(problems, rel, f'{what}: its {prop} is no Qt.resolvedUrl("<Name>.qml") of a string literal')
    elif not re.match(r"[A-Z]\w*\.qml\Z", url):
        problem(problems, rel, f'{what}: its {prop} "{url}" is no <Name>.qml beside the manifest (a type name)')
    elif not os.path.isfile(os.path.join(shell, "modules", m, url)):
        problem(problems, rel, f"{what}: its {prop} {url} doesn't exist")
    else:
        return url
    return None


def registry_code(shell, path):
    """A registry file's text and its code without comments and strings'
    contents (strip), or None when it can't be read."""
    try:
        with open(os.path.join(shell, path), encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return None
    return text, strip(text)


def core_ids(shell):
    """The ids no module panel may take: the core views' `id: "<id>"`
    literals and the modes in `fixed: [...]` of registry/Views.qml."""
    read = registry_code(shell, VIEWS)
    if read is None:
        return []
    text, code = read
    ids = [text[m.start(1) + 1 : m.end(1) - 1] for m in re.finditer(r"\bid\s*:\s*" + QUOTED, code)]
    fixed = re.search(r"\bfixed\s*:\s*\[([^\]]*)\]", code)
    if fixed:
        at = fixed.start(1)
        ids += [text[at + m.start(1) + 1 : at + m.end(1) - 1] for m in re.finditer(QUOTED, fixed.group(1))]
    return ids


def core_parts(shell):
    """The names no module bar part may take: the core parts' `name: "<x>"`
    literals of registry/BarParts.qml."""
    read = registry_code(shell, BAR_PARTS)
    if read is None:
        return []
    text, code = read
    return [text[m.start(1) + 1 : m.end(1) - 1] for m in re.finditer(r"\bname\s*:\s*" + QUOTED, code)]


def named_of(modules, manifests, shell, spec, prop, kind, placeholder, core, core_is):
    """Every module's `spec` with a name and a file in `prop` as (module,
    name, type), in folder order and then as written, and their problems:
    no name, a core name (`core`, said as `core_is`), no or a bad file, a
    name in two modules or twice in one. `kind` and `placeholder` word the
    texts."""
    problems, found, owners = [], [], {}
    for m in modules:
        rel = f"modules/{m}/Module.qml"
        for own in specs(manifests[m], spec):
            name = literal_at(own, r"\bname\s*:\s*" + QUOTED)
            if name is None:
                problem(problems, rel, f"a {kind} has no name: {placeholder} (a string literal)")
                continue
            owners.setdefault(name, []).append(m)
            if name in core:
                problem(problems, rel, f"{kind} {name}: {name} is {core_is}")
            url = file_url(own, prop, f"{kind} {name}", shell, m, rel, problems)
            if url is not None:
                found.append((m, name, url[:-4]))
            elif not re.search(r"\b" + prop + r"\s*:", own[0]):
                problem(problems, rel, f'{kind} {name} has no {prop}: Qt.resolvedUrl("<Name>.qml")')
    for name, where in sorted(owners.items()):
        if len(set(where)) > 1:
            problem(problems, "modules", f"{kind} {name} is in more than one module: {', '.join(sorted(set(where)))}")
        elif len(where) > 1:
            problem(problems, f"modules/{where[0]}/Module.qml", f"{kind} {name} is declared more than once")
    return found, problems


def panels_of(shell, modules, manifests):
    """Every module panel as (module, name, view type) and the problems of
    the panels."""
    return named_of(modules, manifests, shell, "PanelSpec", "view", "panel", '"<id>"', core_ids(shell),
                    "a core view's id or a mode (registry/Views.qml)")


def parts_of(shell, modules, manifests):
    """Every module bar part as (module, name, part type) and the problems
    of the parts."""
    return named_of(modules, manifests, shell, "BarPartSpec", "part", "bar part", '"<name>"', core_parts(shell),
                    "a core part's name (registry/BarParts.qml)")


def peeks_of(shell, modules, manifests):
    """The problems of the modules' peek kinds (PeekSpec): a `content`, where
    one is set, is Qt.resolvedUrl("<Name>.qml") of a file beside the
    manifest."""
    problems = []
    for m in modules:
        rel = f"modules/{m}/Module.qml"
        for own in specs(manifests[m], "PeekSpec"):
            kind = literal_at(own, r"\bkind\s*:\s*" + QUOTED)
            file_url(own, "content", f"peek {kind if kind is not None else '(no kind)'}", shell, m, rel, problems)
    return problems


def mains_of(shell, modules):
    """The modules with a Main.qml (folder order), and the problems of those
    files: each one's root is a Scope (or <Quickshell qualifier>.Scope), and
    it is no singleton."""
    problems, mains = [], []
    for m in modules:
        rel = f"modules/{m}/Main.qml"
        path = os.path.join(shell, rel)
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8") as f:
            text = f.read()
        mains.append(m)
        if is_singleton(text):
            problem(problems, rel, "is a singleton (pragma Singleton); Main.qml is a Scope the shell creates while the module is on")
        root, _ = top_level(text)
        alias = alias_of(text, "Quickshell")
        if root not in ["Scope"] + ([f"{alias}.Scope"] if alias else []):
            problem(problems, rel, f"the root object is {root or 'missing'}, not Scope")
    return mains, problems


def ipc_problems(shell):
    """The problems of the IPC targets: every IpcHandler (also under a
    qualifier) in shell/ outside generated/ has a string literal `target:`,
    no target is declared twice, and in a module only its Main.qml has
    handlers."""
    problems, owners = [], {}
    for file in qml_files(shell):
        rel = os.path.relpath(file, shell)
        top = rel.split(os.sep)[0]
        if top == "generated" or not file.endswith(".qml"):
            continue
        with open(file, encoding="utf-8") as f:
            text = f.read()
        code = strip(text)
        handlers = [own_text(code, text, m.end() - 1) for m in re.finditer(r"(?<![\w.])(?:[A-Za-z_]\w*\.)?IpcHandler\s*\{", code)]
        parts = rel.split(os.sep)
        if handlers and top == "modules" and not (len(parts) == 3 and parts[2] == "Main.qml"):
            problem(problems, rel, "has an IpcHandler; in a module only Main.qml may (its services can live while the module is off)")
        for own in handlers:
            target = literal_at(own, r"(?m)\btarget\s*:\s*" + QUOTED + r"[ \t]*(?:;|$)")
            if target is None:
                problem(problems, rel, 'an IpcHandler has no target: "<name>" (a string literal)')
            else:
                owners.setdefault(target, []).append(rel)
    for target, where in sorted(owners.items()):
        if len(where) > 1:
            problem(problems, "modules", f"IPC target {target} is declared more than once: {', '.join(sorted(where))}")
    return problems


def qml_files(shell, sub=""):
    """The .qml and .js files of shell/<sub> (sorted), without the modules'
    gallery/ folders (no rule applies to them, see the top)."""
    for dirpath, dirnames, filenames in os.walk(os.path.join(shell, sub)):
        dirnames.sort()
        # A module's folder, shell/modules/<name>
        if os.path.dirname(os.path.relpath(dirpath, shell)) == "modules":
            dirnames[:] = [d for d in dirnames if d != "gallery"]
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
    """The modules (sorted folder names with a Module.qml), their panels
    (panels_of), their bar parts (parts_of), the modules with a Main.qml
    (mains_of) and the problems."""
    mods_dir = os.path.join(shell, "modules")
    modules, problems = list_modules(shell)
    manifests = read_manifests(shell, modules)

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
        alias = alias_of(text, "qs.registry")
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
        for file in qml_files(shell, os.path.join("modules", m)):
            if file.endswith(".qml"):
                with open(file, encoding="utf-8") as f:
                    if is_singleton(f.read()):
                        singletons.setdefault(os.path.basename(file)[:-4], []).append(m)
    for s, owners in sorted(singletons.items()):
        if len(owners) > 1:
            problem(problems, "modules", f"singleton {s} is in more than one module: {', '.join(owners)}")

    # The libraries import only Qt and Quickshell
    for file in qml_files(os.path.join(shell, "lib")):
        rel = os.path.relpath(file, shell)
        with open(file, encoding="utf-8") as f:
            text = f.read()
        for quoted, name in imports(text):
            what = f'"{quoted}"' if quoted is not None else name
            if quoted is not None or not LIB_IMPORTS.match(name):
                problem(problems, rel, f"imports {what}; lib/ imports only QtQuick, QtQml, Quickshell and their submodules")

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

    panels, panel_problems = panels_of(shell, modules, manifests)
    problems += panel_problems
    parts, part_problems = parts_of(shell, modules, manifests)
    problems += part_problems
    problems += peeks_of(shell, modules, manifests)
    mains, main_problems = mains_of(shell, modules)
    problems += main_problems
    problems += ipc_problems(shell)
    return modules, panels, parts, mains, problems


def read_manifests(shell, modules):
    manifests = {}
    for m in modules:
        with open(os.path.join(shell, "modules", m, "Module.qml"), encoding="utf-8") as f:
            manifests[m] = f.read()
    return manifests


def header(source):
    """The first lines of a generated file. No brace in them: Quickshell's
    import scan stops at the first line with one."""
    return [
        f"// Generated by nix/modules/gen.py from shell/modules/*/{source}; do not",
        "// edit. After adding or removing a module: nix run .#update-modules (or",
        "// python3 nix/modules/gen.py shell).",
    ]


def render(modules):
    lines = header("Module.qml") + [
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


def render_panels(panels):
    lines = header("Module.qml") + [
        "pragma ComponentBehavior: Bound",
        "",
        "import QtQuick",
        "",
    ]
    mods = []
    for m, _, _ in panels:
        if m not in mods:
            mods.append(m)
    if mods:
        lines += ["import qs.services"]
    lines += [f"import qs.modules.{m} as M_{m}" for m in mods]
    if mods:
        lines.append("")
    lines += [
        "// Every module panel's view, by its registry id (PanelSpec.name), in",
        "// IslandBody's panel frame next to the core's views. A view exists only",
        "// while its module is on (<module>.enable): its Repeater creates it when",
        "// that turns true and destroys it when it turns false, so a module off",
        "// at start never creates the services its view reads. Not a singleton:",
        "// Settings imports this folder, and Qt compiles every singleton of a",
        "// folder it imports.",
        "Item {",
        "    id: root",
        "",
        "    // The open panel (IslandBody's): a view is active while it is that one",
        "    property Item current: null",
        "",
        "    anchors.fill: parent",
    ]
    for i, (m, name, view) in enumerate(panels):
        lines += [
            "",
            "    Repeater {",
            f"        model: Settings.moduleOn({json.dumps(m)}) ? 1 : 0",
            "",
            f"        M_{m}.{view} {{",
            f"            id: v{i}",
            f"            viewId: {json.dumps(name)}",
            f"            active: root.current === v{i}",
            "        }",
            "    }",
        ]
    lines.append("}")
    return "\n".join(lines) + "\n"


def render_parts(parts):
    lines = header("Module.qml") + [
        "import QtQuick",
        "",
    ]
    mods = []
    for m, _, _ in parts:
        if m not in mods:
            mods.append(m)
    if mods:
        lines += ["import qs.services"]
    lines += [f"import qs.modules.{m} as M_{m}" for m in mods]
    if mods:
        lines.append("")
    lines += [
        "// Every module bar part, by its name (BarPartSpec.name): a Component",
        "// BarView's zones load while its module is on (<module>.enable), null",
        "// while it is off (a known name that takes no room). Not a singleton:",
        "// Settings imports this folder, and Qt compiles every singleton of a",
        "// folder it imports.",
        "QtObject {",
    ]
    if not parts:
        lines += ["    readonly property var parts: ({})", "}"]
        return "\n".join(lines) + "\n"
    lines.append("    readonly property var parts: ({")
    lines += [
        f"            {json.dumps(name)}: Settings.moduleOn({json.dumps(m)}) ? c{i} : null" + ("," if i < len(parts) - 1 else "")
        for i, (m, name, _) in enumerate(parts)
    ]
    lines.append("        })")
    for i, (m, _, part) in enumerate(parts):
        lines += [
            "",
            f"    readonly property Component c{i}: Component {{",
            f"        M_{m}.{part} {{}}",
            "    }",
        ]
    lines.append("}")
    return "\n".join(lines) + "\n"


def render_mains(mains):
    lines = header("Main.qml") + ["import Quickshell", ""]
    if mains:
        lines += ["import qs.services"]
        lines += [f"import qs.modules.{m} as M_{m}" for m in mains]
        lines.append("")
    lines += [
        "// Every module's runtime Scope (its Main.qml: IPC handlers, Connections,",
        "// its own windows), created while <module>.enable is true and destroyed",
        "// when it turns false. Not a singleton: Settings imports this folder, and",
        "// Qt compiles every singleton of a folder it imports.",
    ]
    if not mains:
        lines.append("Scope {}")
    else:
        lines.append("Scope {")
        for i, m in enumerate(mains):
            if i:
                lines.append("")
            lines += [
                "    LazyLoader {",
                f"        active: Settings.moduleOn({json.dumps(m)})",
                "",
                f"        M_{m}.Main {{}}",
                "    }",
            ]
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
    base = os.path.splitext(os.path.basename(path))[0]
    fd, tmp = tempfile.mkstemp(prefix=f".{base}.", suffix=".tmp", dir=folder)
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

    if args.current:
        modules, _ = list_modules(shell)
        manifests = read_manifests(shell, modules)
        panels, _ = panels_of(shell, modules, manifests)
        parts, _ = parts_of(shell, modules, manifests)
        mains, _ = mains_of(shell, modules)
        stale = False
        for rel, text in [
            (OUT, render(modules)),
            (PANELS_OUT, render_panels(panels)),
            (PARTS_OUT, render_parts(parts)),
            (MAINS_OUT, render_mains(mains)),
        ]:
            try:
                with open(os.path.join(shell, rel), encoding="utf-8") as f:
                    current = f.read() == text
            except OSError:
                current = False
            if not current:
                print(f"modules: shell/{rel} is stale: run nix run .#update-modules", file=sys.stderr)
                stale = True
        return 1 if stale else 0

    modules, panels, parts, mains, problems = scan(shell, args.deps, args.allow)
    for p in problems:
        print(f"modules: {p}", file=sys.stderr)
    if problems:
        return 1
    if not args.valid:
        for rel, text, what in [
            (OUT, render(modules), f"{len(modules)} modules"),
            (PANELS_OUT, render_panels(panels), f"{len(panels)} panels"),
            (PARTS_OUT, render_parts(parts), f"{len(parts)} bar parts"),
            (MAINS_OUT, render_mains(mains), f"{len(mains)} Main.qml"),
        ]:
            wrote = write_atomic(os.path.join(shell, rel), text)
            print(f"{'Wrote' if wrote else 'Unchanged:'} shell/{rel} ({what}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
