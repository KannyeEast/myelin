"""debian-lint.py <packaging/obs>: the Debian package's files as a Debian
system's tools read them, without building (the flake's debian-lint check;
dpkg, make and python-debian on PATH):

- debian/changelog through dpkg-parsechangelog;
- debian/control and debian/copyright through python-debian (every relation
  a package name with an optional version);
- dpkg-source -b over the debian folder and a stand-in upstream tarball: its
  .dsc has the Format, Version and Build-Depends of myelin.dsc (the one the
  build service gets);
- debian/rules: make reads it, it unpacks the fonts tarball from ../SOURCES
  (where the build service puts the package's files) and stops with a clear
  message when the tarball is missing.
Prints every problem; exits 1 if there is any.
"""

import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

from debian import copyright as dep5
from debian import deb822

obs = os.path.abspath(sys.argv[1])
deb = os.path.join(obs, "debian")
problems = []
NAME = re.compile(r"[a-z0-9][a-z0-9+.-]+")


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def relations(where, text):
    # Without the substitution variables (${shlibs:Depends}, ...)
    items = [x for x in (y.strip() for y in text.split(",")) if x and not x.startswith("${")]
    for group in deb822.PkgRelation.parse_relations(", ".join(items)):
        for alt in group:
            if not NAME.fullmatch(alt["name"] or ""):
                problems.append(f"{where}: {alt['name']!r} is no package name")
    return sorted(" ".join(x.split()) for x in items)


if not os.access(os.path.join(deb, "rules"), os.X_OK):
    problems.append("debian/rules is not executable")

r = run(["dpkg-parsechangelog", "-l", os.path.join(deb, "changelog"), "-S", "Version"])
version = r.stdout.strip()
# Its warnings (a badly formatted line) count too
if r.returncode != 0 or not version or r.stderr.strip():
    problems.append(f"debian/changelog: dpkg-parsechangelog failed: {r.stderr.strip()}")

with open(os.path.join(deb, "control"), encoding="utf-8") as f:
    paras = list(deb822.Deb822.iter_paragraphs(f))
if len(paras) != 2 or "Source" not in paras[0] or "Package" not in paras[1]:
    problems.append("debian/control: should be one Source and one Package paragraph")
    sys.exit("\n".join(problems))
source, binary = paras
build_deps = relations("debian/control Build-Depends", source.get("Build-Depends", ""))
for field in ("Depends", "Recommends"):
    relations(f"debian/control {field}", binary.get(field, ""))
for field in ("Maintainer", "Standards-Version", "Homepage"):
    if not source.get(field):
        problems.append(f"debian/control: no {field}")
if not binary.get("Description"):
    problems.append("debian/control: no Description")

try:
    with open(os.path.join(deb, "copyright"), encoding="utf-8") as f:
        dep5.Copyright(f, strict=True)
except Exception as e:  # python-debian raises several kinds
    problems.append(f"debian/copyright: {e}")

with open(os.path.join(obs, "myelin.dsc"), encoding="utf-8") as f:
    dsc = deb822.Dsc(f)
with open(os.path.join(deb, "source", "format"), encoding="utf-8") as f:
    fmt = f.read().strip()


def same(what, got, want):
    if got != want:
        problems.append(f"{what}: {got!r}, not {want!r}")


same("myelin.dsc Source", dsc.get("Source"), source["Source"])
same("myelin.dsc Version", dsc.get("Version"), version)
same("myelin.dsc Format", dsc.get("Format"), fmt)
same("myelin.dsc Build-Depends", relations("myelin.dsc Build-Depends", dsc.get("Build-Depends", "")), build_deps)

with tempfile.TemporaryDirectory() as tmp:
    upstream = re.sub(r"-[^-]*$", "", version)
    tree = os.path.join(tmp, f"{source['Source']}-{upstream}")
    os.makedirs(tree)
    with open(os.path.join(tree, "README"), "w") as f:
        f.write("stand-in upstream tree\n")
    with tarfile.open(os.path.join(tmp, f"{source['Source']}_{upstream}.orig.tar.gz"), "w:gz") as t:
        t.add(tree, arcname=os.path.basename(tree))
    shutil.copytree(deb, os.path.join(tree, "debian"))
    for folder, _, files in os.walk(tree):
        os.chmod(folder, 0o755)
        for n in files:
            os.chmod(os.path.join(folder, n), os.stat(os.path.join(folder, n)).st_mode | 0o644)
    r = run(["dpkg-source", "-b", os.path.basename(tree)], cwd=tmp)
    if r.returncode != 0:
        problems.append(f"dpkg-source -b failed:\n{r.stdout}{r.stderr}")
    else:
        with open(os.path.join(tmp, f"{source['Source']}_{version}.dsc"), encoding="utf-8") as f:
            built = deb822.Dsc(f)
        same("dpkg-source's .dsc Format", built.get("Format"), dsc.get("Format"))
        same("dpkg-source's .dsc Version", built.get("Version"), dsc.get("Version"))
        same(
            "dpkg-source's .dsc Build-Depends",
            relations("dpkg-source Build-Depends", built.get("Build-Depends", "")),
            build_deps,
        )

    # debian/rules, from a build folder beside ../SOURCES
    with open(os.path.join(deb, "rules"), encoding="utf-8") as f:
        m = re.search(r"^FONTS_TARBALL := (\S+)$", f.read(), re.M)
    if not m:
        problems.append("debian/rules: no FONTS_TARBALL")
    else:
        sources = os.path.join(tmp, "SOURCES")
        os.makedirs(sources)
        fonts = os.path.join(sources, m.group(1))
        open(fonts, "w").close()
        r = run(["make", "-n", "-f", "debian/rules", "override_dh_auto_configure"], cwd=tree)
        if r.returncode != 0 or f'tar -xJf "../SOURCES/{m.group(1)}" -C debian/fonts' not in r.stdout:
            problems.append(f"debian/rules doesn't unpack ../SOURCES/{m.group(1)}:\n{r.stdout}{r.stderr}")
        os.unlink(fonts)
        r = run(["make", "-f", "debian/rules", "override_dh_auto_configure"], cwd=tree)
        if r.returncode == 0 or "is in neither ../SOURCES nor .." not in r.stderr:
            problems.append(f"debian/rules goes on without the fonts tarball:\n{r.stdout}{r.stderr}")

for p in problems:
    print(f"debian-lint: {p}", file=sys.stderr)
sys.exit(1 if problems else 0)
