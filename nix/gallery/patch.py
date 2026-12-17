# Builds the gallery's shell config (nix/gallery.nix) from the package's
# shell: the gallery shell.qml in place of the real one, the fixture services
# (nix/gallery/services/, and each module's in its gallery/ folder) in place
# of the backend-facing ones, and the few edits the fixtures need in shipped
# files. Every edit is counted: a source change that moves its anchor fails
# the build instead of rendering stale code.
#
# Usage: patch.py [--offscreen] <package shell dir> <out> <nix/gallery dir> <images dir>
#
# --offscreen: also the edits for the sandbox's smoke run (no Wayland, the
# software renderer): the side strip as a FloatingWindow, ClippingRectangle
# (a shader the software renderer doesn't draw) as a clipped Rectangle.
import os
import shutil
import sys

args = sys.argv[1:]
offscreen = args[0] == "--offscreen"
if offscreen:
    args = args[1:]
src, out, gallery, images = args

shutil.copytree(src, out)
for root, dirs, files in os.walk(out):
    os.chmod(root, 0o755)
    for f in files:
        os.chmod(os.path.join(root, f), 0o644)


def edit(path, old, new, count=1):
    p = os.path.join(out, path)
    s = open(p).read()
    n = s.count(old)
    assert n == count, f"{path}: {n} x {old!r}, expected {count}"
    open(p, "w").write(s.replace(old, new))


def find(name, module=None):
    """The path of the one file called `name` in the shell, wherever it
    lives (core or a module's folder). With `module`, a file of that module:
    None while the shell has no such module folder (a build without it)."""
    if module is not None and not os.path.isdir(os.path.join(out, "modules", module)):
        return None
    hits = sorted(os.path.relpath(os.path.join(root, name), out) for root, dirs, files in os.walk(out) if name in files)
    assert len(hits) == 1, f"{name}: {len(hits)} files of that name, expected 1: {hits}"
    return hits[0]


# The fixture services replace these files (same name, same interface)
fixtures = sorted(f for f in os.listdir(os.path.join(gallery, "services")) if f.endswith(".qml"))
for f in fixtures:
    target = os.path.join(out, "services", f)
    assert f == "Fixture.qml" or os.path.exists(target), f"services/{f}: no such service in the shell"
    shutil.copy(os.path.join(gallery, "services", f), target)
    os.chmod(target, 0o644)

# ... and a module's fixtures (modules/<name>/gallery/X.qml) its files of the
# same name; then its gallery/ folder goes (the gallery's data gets its own
# folder, gallery/ at the top, below)
modules = os.path.join(out, "modules")
for m in sorted(os.listdir(modules)) if os.path.isdir(modules) else []:
    folder = os.path.join(modules, m, "gallery")
    if not os.path.isdir(folder):
        continue
    for f in sorted(os.listdir(folder)):
        assert f.endswith(".qml"), f"modules/{m}/gallery/{f}: a module's gallery/ holds only fixtures (.qml)"
        target = os.path.join(modules, m, f)
        assert os.path.exists(target), f"modules/{m}/gallery/{f}: no such file in the module"
        shutil.copy(os.path.join(folder, f), target)
    shutil.rmtree(folder)

# Backends only the replaced services used
for f in ["Niri.qml", "HyprlandIpc.qml"]:
    os.remove(os.path.join(out, "services", f))
store = find("NotificationStore.qml", "notifications")
if store:
    os.remove(os.path.join(out, store))

# The fixture tray items are plain objects
item = find("TrayItem.qml", "tray")
if item:
    edit(item, "    required property SystemTrayItem item", "    required property var item")
    edit(item, "import Quickshell.Services.SystemTray\n", "")

# Fixture notifications have actions without a live notification
entry = find("NotificationEntry.qml", "notifications")
if entry:
    edit(
        entry,
        "    readonly property var actions: notif ? notif.actions : []",
        "    property var fixtureActions: []\n    readonly property var actions: notif ? notif.actions : fixtureActions",
    )

# The real Apps (search and ranking) over the fixture's desktop entries
apps = find("Apps.qml", "launcher")
if apps:
    edit(
        apps,
        "    readonly property var applications: DesktopEntries.applications.values",
        "    readonly property var applications: Fixture.apps",
    )

# The gallery's own shell.qml and data; scenarios.json with its looks
# expanded (expand.py), which --list and finish.py read too
shutil.copy(os.path.join(gallery, "shell.qml"), os.path.join(out, "shell.qml"))
os.makedirs(os.path.join(out, "gallery"))
for f in ["world.json", "launcher-usage.json", "launcher-history.json"]:
    shutil.copy(os.path.join(gallery, f), os.path.join(out, "gallery", f))
sys.dont_write_bytecode = True
sys.path.insert(0, gallery)
import expand  # noqa: E402

assert expand.main([os.path.join(gallery, "scenarios.json"), os.path.join(out, "gallery", "scenarios.json")]) == 0, "scenarios.json: see above"
shutil.copytree(images, os.path.join(out, "gallery", "images"))
for root, dirs, files in os.walk(out):
    os.chmod(root, 0o755)
    for f in files:
        os.chmod(os.path.join(root, f), 0o644)

if offscreen:
    p = os.path.join(out, "island/SideStrip.qml")
    s = open(p).read()
    for old, new in [
        ("PanelWindow {", "FloatingWindow {"),
        ("    anchors.top: true\n", ""),
        ("    exclusionMode: ExclusionMode.Ignore\n", ""),
        ('    WlrLayershell.layer: WlrLayer.Overlay\n', ""),
        ('    WlrLayershell.namespace: "myelin-side"\n', ""),
        ("    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None\n", ""),
        ("    mask: Region {\n        item: strip\n    }\n", ""),
    ]:
        assert s.count(old) == 1, f"island/SideStrip.qml: {old!r}"
        s = s.replace(old, new)
    open(p, "w").write(s)
    # Found by name: a view keeps its edit when it moves into a module
    edit(find("MediaView.qml"), "        ClippingRectangle {\n", "        Rectangle {\n            clip: true\n")
    edit(find("WallpaperView.qml"), "    component Frame: ClippingRectangle {\n", "    component Frame: Rectangle {\n        clip: true\n")
    edit(find("NotificationIcon.qml"), "    ClippingRectangle {\n        id: rounded\n", "    Rectangle {\n        id: rounded\n        clip: true\n")
    edit(find("NotificationIcon.qml"), "root.radius > 0 ? rounded.contentItem : root", "root.radius > 0 ? rounded : root")
    edit("lock/LockAvatar.qml", "ClippingRectangle {\n    id: root\n", "Rectangle {\n    id: root\n    clip: true\n")
