# Expands the looks of nix/gallery/scenarios.json: a scenario's
# `"looks": ["light", ...]` becomes one more scenario per look,
# `<name>@<look>`, right after it (index.html shows them side by side). A look
# (the `looks` table at the top of scenarios.json) is a desc line and the
# settings and world it merges over the scenario's, last, the way the gallery
# shell merges (Fixture.merge: objects by key, anything else replaced).
#
# A scenario that sets a key its look sets fails (the look would silently
# replace what the scenario shows), as do a look that doesn't exist, a name
# with "@" in scenarios.json and a name used twice.
#
# Usage:
#   expand.py <scenarios.json> <out.json>      the expanded file (patch.py,
#                                              for the gallery shell, --list
#                                              and finish.py)
#   expand.py --check <scenarios.json> <coverage.json>
#                                              the flake check: also every
#                                              `use` names a set, every
#                                              coverage name exists, every
#                                              scenario of scenarios.json is
#                                              in coverage.json, every row of
#                                              it names scenarios or says why
#                                              not (unreachable), `press` only
#                                              in `late`
import json
import sys


def is_object(v):
    return isinstance(v, dict)


def merge(a, b):
    """Fixture.merge: b over a, objects merged by key, anything else replaced."""
    if not is_object(a) or not is_object(b):
        return b
    out = dict(a)
    for k, v in b.items():
        out[k] = merge(a[k], v) if k in a else v
    return out


def leaves(v, path=()):
    """The key paths an object sets (an array or a value ends a path)."""
    if is_object(v):
        for k, x in v.items():
            yield from leaves(x, path + (k,))
    else:
        yield path


def overlap(a, b):
    """Paths of `a` that set what one of `b` sets (equal, or one inside the other)."""
    return sorted({".".join(p) for p in a for q in b if p[: len(q)] == q or q[: len(p)] == p})


def expand(data):
    """The scenarios with their looks expanded, and the problems found."""
    looks = data.get("looks", {})
    sets = data.get("sets", {})
    problems = []
    for name, look in looks.items():
        extra = sorted(set(look) - {"desc", "settings", "world"})
        if extra:
            problems.append(f"look {name}: unknown keys {', '.join(extra)} (a look has desc, settings, world)")
        if not look.get("desc"):
            problems.append(f"look {name}: no desc")
    out = []
    for s in data["scenarios"]:
        if "@" in s["name"]:
            problems.append(f"{s['name']}: \"@\" is for the looks' variants (<name>@<look>)")
        base = {k: v for k, v in s.items() if k != "looks"}
        out.append(base)
        # What the scenario sets, as the shell merges it: its sets, then its
        # world; its settings, then its overrides (the last layer)
        world = {}
        for u in s.get("use", []):
            world = merge(world, sets.get(u, {}))
        world = merge(world, s.get("world", {}))
        settings = merge(s.get("settings", {}), s.get("overrides", {}))
        for name in s.get("looks", []):
            look = looks.get(name)
            if look is None:
                problems.append(f"{s['name']}: no look named {name}")
                continue
            for part, own in [("settings", settings), ("world", world)]:
                clash = overlap(list(leaves(own)), list(leaves(look.get(part, {}))))
                if clash:
                    problems.append(f"{s['name']}@{name}: the scenario sets {part} {', '.join(clash)}, which the look sets")
            v = dict(base)
            v["name"] = f"{s['name']}@{name}"
            v["desc"] = f"{look.get('desc', '')} Base: `{s['name']}`."
            for part in ["settings", "world"]:
                if part in look:
                    v[part] = merge(s.get(part, {}), look[part])
            out.append(v)
    seen = set()
    for s in out:
        if s["name"] in seen:
            problems.append(f"{s['name']}: more than one scenario of that name")
        seen.add(s["name"])
    return {"sets": sets, "scenarios": out}, problems


def check(data, expanded, coverage):
    """The flake check's problems beyond the expansion's."""
    problems = []
    sets = data.get("sets", {})
    names = {s["name"] for s in expanded["scenarios"]}
    for s in data["scenarios"]:
        for u in s.get("use", []):
            if u not in sets:
                problems.append(f"{s['name']}: no set named {u}")
        for st in s.get("steps", []):
            if st and st[0] == "press":
                problems.append(f"{s['name']}: press only in late (released before the next scenario)")
    covered = set()
    for row in coverage["rows"]:
        for n in row.get("scenarios", []):
            covered.add(n)
            if n not in names:
                problems.append(f"coverage.json: {row['view']} / {row['branch']}: no scenario {n}")
        if not row.get("scenarios") and not row.get("unreachable"):
            problems.append(f"coverage.json: {row['view']} / {row['branch']}: neither scenarios nor unreachable")
    for s in data["scenarios"]:
        if s["name"] not in covered:
            problems.append(f"{s['name']}: in no row of coverage.json")
    return problems


def main(args):
    if args[:1] == ["--check"]:
        src, cov = args[1:]
        data = json.load(open(src))
        expanded, problems = expand(data)
        problems += check(data, expanded, json.load(open(cov)))
    else:
        src, dst = args
        expanded, problems = expand(json.load(open(src)))
        if not problems:
            with open(dst, "w") as f:
                json.dump(expanded, f, indent=1, ensure_ascii=False)
                f.write("\n")
    for p in problems:
        print(f"gallery scenarios: {p}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
