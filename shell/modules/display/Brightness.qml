pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib
import qs.services

import "Outputs.js" as Outputs

// Brightness of the displays and of the keyboard light.
//
// - Built-in panel: one backlight from /sys/class/backlight (type firmware
//   before platform before raw; a laptop with a hybrid GPU can have several;
//   one with max_brightness 0 is skipped, and so are ddcci* ones: the ddcci
//   kernel driver's monitors, which DDC below covers). Its output is the first
//   monitor named eDP*, LVDS* or DSI*.
// - Keyboard light: the first /sys/class/leds/*::kbd_backlight (like
//   `brightnessctl -d '*::kbd_backlight'`).
// - External monitors (display.ddc): DDC/CI through ddcutil (README,
//   Dependencies), VCP feature 10, one display per monitor that answers. Needs
//   read/write access to /dev/i2c-* (NixOS: hardware.i2c.enable, which the
//   myelin module turns on); without it one warning, no DDC displays.
//
// Backlight and keyboard light are written through logind
// (Session.SetBrightness, with the system's busctl): no write access to
// sysfs needed, and it works only while this session is in the foreground
// (another session's refusal is ignored quietly).
//
// Levels (0..1) follow brightness.curve for the backlight: "exponential"
// is brightnessctl's -e (level = (raw/max)^(1/exponent)), "linear" raw/max.
// DDC monitors and the keyboard light are always linear: a monitor's VCP 10
// is its own perceptual scale, and a keyboard light has a few steps only.
// Backlight writes never go below display.min percent through the curve,
// and never below one raw step, so the panel never goes black; while the
// old brightness.min (raw units) is set, it is the lowest raw value
// instead. Steps (display.step percent) work like brightnessctl's
// relative ones: through the curve, and a step that would change nothing
// moves one raw unit. A keyboard light with at most 10 steps moves one step.
//
// Writes: one per device at a time; while one runs, only the newest value
// waits. The value asked for (`wanted`) shows at once. A DDC monitor (100 ms
// or more per write) is written ddcSettle ms after the last change (a drag
// sends one value once it stops), and `waiting` holds until it answered.
// Reads (sysfs watch and poll,
// DDC getvcp) are dropped while a write runs or waits, and so is a read
// that started before the last change (`generation`). A failed write drops
// `wanted` and reads the device again. DDC jobs (getvcp, setvcp) of one bus
// run one at a time; `ddcutil detect` waits until every bus is idle and
// holds new jobs until it ends.
//
// Reading changes made elsewhere (other tools, firmware hotkeys): sysfs files
// are watched and polled every brightness.poll ms (0: off; 1 to 199 count as
// 200); DDC monitors are read at start, after a rescan, when the display
// view opens and after a failed write (the bus is slow, so not polled). Such
// changes move the sliders but never peek: only the key functions below
// return a display to peek.
//
// Linked (the display view's chip, kept until myelin restarts): a display
// moved through lead() moves every other one by as much as it moved
// itself (within its own range: a lead at its floor or at 100 % moves
// nobody further), each keeping its offset from the level it had when
// Linked turned on (a display that came later from the level it had then),
// so a display held at an end gets its offset back on the way back; one
// held at an end that leads starts from where it is, its offset gone. The
// brightness keys follow it too: with Linked on they move the display on
// their output (else the first), and the others with it, whatever
// brightness.keys says.
//
// Rescans: at start, 2 s after the monitors change (and once more 10 s
// later while a monitor still has no display: a monitor answers DDC a
// while after it is plugged in), and when display.ddc changes.
//
// All of it only while the display module is on (`live`). The display view
// and the module's Main.qml touch this singleton only then; still there
// after the module turned off, it scans, detects and polls nothing and
// drops its DDC monitors, and turned on again it rescans.
Singleton {
    id: root

    readonly property var config: Settings.brightness
    // The display module is on (display.enable)
    readonly property bool live: Settings.moduleOn("display")

    // Test-only: the sysfs root, for a fake tree in the offscreen tests
    readonly property string sysfs: Quickshell.env("MYELIN_SYSFS") || "/sys"

    // Backlight and keyboard light (Device objects)
    property var sysDevices: []
    // DDC monitors, by bus number
    property var ddcDevices: []
    readonly property var devices: sysDevices.concat(ddcDevices)

    // What the display view shows: the backlight, then the DDC monitors
    // that were read at least once (max known)
    readonly property var displays: devices.filter(d => d.kind !== "leds" && d.max > 0)
    readonly property var keyboard: sysDevices.find(d => d.kind === "leds" && d.max > 0) ?? null

    // The display view is open (DisplayView sets it): DDC monitors are read
    // again
    property bool viewing: false

    // The old brightness.min (raw units) is set: it is the backlight's
    // lowest value in place of display.min
    readonly property bool rawMin: Settings.isSet(Settings.values, "brightness.min")

    // A DDC write waits this long after the last change (a drag's end)
    readonly property int ddcSettle: 250

    // Every display moves with the one led (lead()); the view's chip
    property bool linked: false
    // How far the linked displays moved since Linked turned on (a level)
    property real linkShift: 0

    onLinkedChanged: {
        linkShift = 0;
        for (const d of displays)
            d.linkLevel = linked ? d.level : -1;
    }

    // A detect is due: it starts once every bus is idle; new DDC jobs wait
    property bool detectWanted: false
    // The monitors changed: after that rescan, check for monitors without a
    // display (see lateRescan)
    property bool hotplugCheck: false

    // One display or the keyboard light
    component Device: QtObject {
        id: device

        // "backlight", "leds" or "ddc"
        required property string kind
        // sysfs folder name, or the I2C bus number
        required property string name
        // sysfs folder ("" for DDC)
        property string dir: ""
        // Wayland output name ("" when unknown)
        property string output: ""
        // "Built-in", "Keyboard", or a monitor's model (else its output or bus)
        property string label: ""
        // 0 while unknown (a DDC monitor not read yet)
        property int max: 0
        // The last value read (or written)
        property int raw: 0
        // A value asked for and not written yet (-1: none); shown at once
        property int wanted: -1
        // The newest value waiting for the running write to end (-1: none)
        property int pending: -1
        // DDC: a getvcp is due
        property bool readWanted: false
        // Linked: its level when Linked turned on (or when it joined); -1
        // while it hasn't
        property real linkLevel: -1
        // Bumped by every change asked for; a read started before it is stale
        property int generation: 0

        readonly property int target: wanted >= 0 ? wanted : raw
        readonly property real level: root.levelOf(device, target)
        readonly property bool busy: job.running
        // DDC: a value asked for that the monitor hasn't taken yet (the
        // view shows "…")
        readonly property bool waiting: kind === "ddc" && wanted >= 0

        // The running job: "set" or "get", its value and the generation it
        // started at
        property string jobKind: ""
        property int jobValue: 0
        property int jobGen: 0
        property int jobCode: -1
        readonly property string jobOut: jobStdout.text
        readonly property string jobErr: jobStderr.text

        property Process job: Process {
            stdout: StdioCollector {
                id: jobStdout
            }
            stderr: StdioCollector {
                id: jobStderr
            }
            onExited: code => device.jobCode = code
            onRunningChanged: if (!running)
                root.jobDone(device)
        }

        // DDC: the write waits until the changes stop
        property Timer settle: Timer {
            interval: root.ddcSettle
            onTriggered: root.kick(device)
        }

        // Read on demand (readSysfs): reload() then text() reads the file
        // right then, so a read can't overlap a write's bookkeeping. The
        // watch only signals.
        property FileView view: FileView {
            path: device.dir === "" ? "" : device.dir + (device.kind === "leds" ? "/brightness" : "/actual_brightness")
            preload: false
            blockAllReads: true
            watchChanges: device.dir !== ""
            printErrors: false
            onFileChanged: root.readSysfs(device)
        }
    }

    Component {
        id: deviceComponent

        Device {}
    }

    function exponentOf(d: var): real {
        return d.kind === "backlight" && config.curve === "exponential" ? config.exponent : 1;
    }

    // The lowest raw value a write may set: for the backlight
    // brightness.min while it is set, else display.min through the curve
    // and at least 1 (never black)
    function lowest(d: var): int {
        if (d.kind !== "backlight")
            return 0;
        return Math.min(rawMin ? Settings.resolved("brightness.min") : Math.max(1, curveRaw(d, Settings.display.min / 100)), d.max);
    }

    function clampRaw(d: var, v: int): int {
        return Math.max(lowest(d), Math.min(d.max, v));
    }

    // Raw value -> level 0..1 (brightnessctl's val_to_percent / 100)
    function levelOf(d: var, raw: int): real {
        if (!d || d.max <= 0)
            return 0;
        return Math.pow(Math.max(0, Math.min(raw, d.max)) / d.max, 1 / exponentOf(d));
    }

    // Level 0..1 -> raw value (brightnessctl's percent_to_val)
    function curveRaw(d: var, level: real): int {
        return Math.round(Math.pow(Math.max(0, Math.min(1, level)), exponentOf(d)) * d.max);
    }

    // The same, clamped to [lowest, max]
    function rawOf(d: var, level: real): int {
        return clampRaw(d, curveRaw(d, level));
    }

    // One step up (dir 1) or down (-1) from the value asked for last, else
    // the one read; brightnessctl's relative step
    function stepRaw(d: var, dir: int): int {
        const cur = d.target;
        let mod = dir;
        if (!(d.kind === "leds" && d.max <= 10)) {
            const e = exponentOf(d);
            const percent = Math.pow(cur / d.max, 1 / e) * 100;
            mod = Math.round(Math.pow(Math.max(0, percent + dir * Settings.display.step) / 100, e) * d.max) - cur;
            if (mod === 0)
                mod = dir;
        }
        return clampRaw(d, cur + mod);
    }

    function alive(d: var): bool {
        return d !== null && devices.includes(d);
    }

    // Asks for a raw value: shown at once, written when the device is free.
    // False when it is what the device has (or is about to get) already.
    function setRaw(d: var, v: int): bool {
        if (!alive(d) || d.max <= 0 || v === d.target)
            return false;
        d.wanted = v;
        d.pending = v;
        d.generation++;
        if (d.kind === "ddc")
            d.settle.restart();
        else
            kick(d);
        return true;
    }

    // A slider (Linked aside)
    function setLevel(d: var, level: real): void {
        if (alive(d) && d.max > 0)
            setRaw(d, rawOf(d, level));
    }

    // The display view's first slider, and the keys while Linked is on: `d`
    // to `level`, and with Linked every other display by as much as `d`
    // moved
    function lead(d: var, level: real): void {
        if (!linked || !displays.includes(d)) {
            setLevel(d, level);
            return;
        }
        // A display that came after Linked turned on joins at its level
        for (const o of displays) {
            if (o.linkLevel < 0)
                o.linkLevel = o.level - linkShift;
        }
        // The range `d` can show; held outside it, it starts from where it
        // is (else the others would jump by what it was held back)
        const low = levelOf(d, lowest(d));
        const here = d.linkLevel + linkShift;
        if (here < low || here > 1)
            d.linkLevel = Math.max(low, Math.min(1, here)) - linkShift;
        linkShift = Math.max(low, Math.min(1, level)) - d.linkLevel;
        for (const o of displays)
            setLevel(o, o.linkLevel + linkShift);
    }

    // The displays the keys change: all, or with brightness.keys "focused"
    // the ones on `output` (all when none is there)
    function keyTargets(output: string): var {
        if (config.keys !== "focused")
            return displays;
        const there = displays.filter(d => Outputs.onOutput(d, output));
        return there.length > 0 ? there : displays;
    }

    // Applies `f(display)` (a raw value) to the key targets. Returns the
    // display to peek: the one on `output` if it changed, else the first that
    // changed; when none changed (already at the end), the one on `output`,
    // else the first. null without displays. With Linked on: the display on
    // `output` (else the first) leads, the others follow; it peeks.
    function change(output: string, f: var): var {
        if (linked) {
            const d = Outputs.onOutputOrFirst(displays, output);
            if (d !== null)
                lead(d, levelOf(d, f(d)));
            return d;
        }
        const targets = keyTargets(output);
        let first = null;
        let focused = null;
        for (const d of targets) {
            if (setRaw(d, f(d))) {
                first = first ?? d;
                if (Outputs.onOutput(d, output))
                    focused = focused ?? d;
            }
        }
        return focused ?? first ?? Outputs.onOutputOrFirst(targets, output);
    }

    // Brightness keys: one step; `output` is the focused one
    function step(dir: int, output: string): var {
        return change(output, d => stepRaw(d, dir));
    }

    // Brightness keys: a level in percent (through the curve, like
    // `brightnessctl -e set 50%`)
    function setPercent(percent: int, output: string): var {
        const level = Math.max(0, Math.min(100, percent)) / 100;
        return change(output, d => rawOf(d, level));
    }

    // Keyboard light keys: one step; returns the keyboard light, or null
    function stepKeyboard(dir: int): var {
        const k = keyboard;
        if (k === null)
            return null;
        setRaw(k, stepRaw(k, dir));
        return k;
    }

    // One line per display and the keyboard light: "<label> <percent>%"
    function describe(): string {
        const lines = displays.map(d => `${Outputs.nameOf(d, " (", ")")} ${Format.percent(d.level)}`);
        if (keyboard !== null)
            lines.push(`Keyboard ${Format.percent(keyboard.level)}`);
        return lines.join("\n");
    }

    // A warning logged once per key (Log, tag "brightness")
    function warnOnce(key: string, text: string): void {
        Log.warnOnce("brightness", key, text);
    }

    // Starts the device's next job when it is free: the waiting write, else
    // (DDC) a due read. DDC jobs wait while a detect is due or running, and
    // while the changes asked for still settle.
    function kick(d: var): void {
        if (!alive(d) || d.job.running || d.settle.running)
            return;
        if (d.kind === "ddc" && (detectWanted || detect.running))
            return;
        if (d.pending >= 0) {
            const v = d.pending;
            d.pending = -1;
            run(d, "set", v);
        } else if (d.kind === "ddc" && d.readWanted) {
            d.readWanted = false;
            run(d, "get", 0);
        }
    }

    function run(d: var, kind: string, v: int): void {
        d.jobKind = kind;
        d.jobValue = v;
        d.jobGen = d.generation;
        d.jobCode = -1;
        if (d.kind === "ddc")
            d.job.command = kind === "get" ? ["ddcutil", "--bus", d.name, "--brief", "getvcp", "10"] : ["ddcutil", "--bus", d.name, "--noverify", "setvcp", "10", String(v)];
        else
            d.job.command = ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "SetBrightness", "ssu", d.kind, d.name, String(v)];
        d.job.running = true;
    }

    // A job ended (or never started: jobCode stays -1)
    function jobDone(d: var): void {
        const kind = d.jobKind;
        if (kind === "")
            return;
        d.jobKind = "";
        const code = d.jobCode;
        const err = d.jobErr.trim();
        if (kind === "set") {
            if (code === 0) {
                // A newer value waiting keeps `wanted`
                if (d.pending < 0) {
                    d.raw = d.jobValue;
                    d.wanted = -1;
                }
            } else {
                writeFailed(d, code, err);
                d.wanted = -1;
                d.pending = -1;
                if (d.kind === "ddc")
                    d.readWanted = true;
                else
                    Qt.callLater(() => root.readSysfs(d));
            }
        } else if (kind === "get") {
            const m = /^VCP 10 C (\d+) (\d+)/m.exec(d.jobOut);
            // A failed read (a monitor in standby doesn't answer) keeps the
            // display and its last value, without a warning
            if (code === 0 && m && Number(m[2]) > 0 && d.generation === d.jobGen && d.wanted < 0 && d.pending < 0) {
                d.max = Number(m[2]);
                d.raw = Math.min(Number(m[1]), d.max);
            } else if (code === -1) {
                warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            }
        }
        if (d.kind === "ddc" && detectWanted)
            Qt.callLater(tryDetect);
        else
            Qt.callLater(() => root.kick(d));
    }

    function writeFailed(d: var, code: int, err: string): void {
        if (code === -1) {
            if (d.kind === "ddc")
                warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            else
                warnOnce("busctl-missing", "busctl not found; can't set the brightness (it comes with systemd)");
            return;
        }
        if (d.kind === "ddc") {
            warnOnce("ddc-" + d.name, `setting ${d.label} (bus ${d.name}) failed: ${err || "exit " + code}`);
            return;
        }
        // Another session (a greeter, another user) is in the foreground
        if (/not in foreground/i.test(err))
            return;
        warnOnce(d.kind + "-" + err, `setting ${d.name} through logind failed: ${err || "exit " + code}`);
    }

    // Reads a backlight or keyboard light file, unless a write runs or waits
    function readSysfs(d: var): void {
        if (!alive(d) || d.kind === "ddc" || d.job.running || d.pending >= 0 || d.wanted >= 0)
            return;
        d.view.reload();
        const v = parseInt(d.view.text(), 10);
        if (!isNaN(v) && v >= 0)
            d.raw = Math.min(v, d.max);
    }

    // Everything read again: sysfs at once, DDC through the bus queues
    function refresh(): void {
        for (const d of sysDevices)
            readSysfs(d);
        for (const d of ddcDevices) {
            d.readWanted = true;
            kick(d);
        }
    }

    // The built-in panel's output: the first monitor named eDP*, LVDS* or DSI*
    function builtInOutput(): string {
        for (const s of Quickshell.screens) {
            if (/^(eDP|LVDS|DSI)/.test(s.name))
                return s.name;
        }
        return "";
    }

    function rescan(): void {
        if (!live) {
            dropDdc();
            return;
        }
        if (scan.running)
            scan.again = true;
        else
            scan.running = true;
        rescanDdc();
    }

    function rescanDdc(): void {
        if (!live || !Settings.display.ddc) {
            dropDdc();
            return;
        }
        detectWanted = true;
        tryDetect();
    }

    // Starts the due detect once every bus is idle
    function tryDetect(): void {
        if (!detectWanted || detect.running || ddcDevices.some(d => d.job.running))
            return;
        detectWanted = false;
        detect.running = true;
    }

    function dropDdc(): void {
        const old = ddcDevices;
        ddcDevices = [];
        for (const d of old)
            d.destroy();
    }

    // The scan's lines: "<backlight|leds> <type|-> <max> <current> <name>"
    function scanned(text: string): void {
        const found = [];
        for (const line of text.split("\n")) {
            const f = line.split(" ");
            if (f.length < 5)
                continue;
            const max = parseInt(f[2], 10);
            const cur = parseInt(f[3], 10);
            const name = f.slice(4).join(" ");
            if (!(max > 0) || name === "")
                continue;
            if (f[0] === "backlight" && name.startsWith("ddcci"))
                continue;
            found.push({
                kind: f[0],
                type: f[1],
                max: max,
                cur: isNaN(cur) ? 0 : cur,
                name: name
            });
        }
        const rank = b => {
            const i = ["firmware", "platform", "raw"].indexOf(b.type);
            return i < 0 ? 3 : i;
        };
        // sort() is stable: equal types keep the folder order
        const backlight = found.filter(b => b.kind === "backlight").sort((a, b) => rank(a) - rank(b))[0];
        const leds = found.find(b => b.kind === "leds");
        const want = [backlight, leds].filter(b => b !== undefined);

        const output = builtInOutput();
        const next = [];
        for (const w of want) {
            let d = sysDevices.find(o => o.kind === w.kind && o.name === w.name);
            if (!d) {
                d = deviceComponent.createObject(root, {
                    kind: w.kind,
                    name: w.name,
                    dir: `${sysfs}/class/${w.kind}/${w.name}`,
                    raw: Math.min(w.cur, w.max)
                });
            }
            d.max = w.max;
            d.output = w.kind === "backlight" ? output : "";
            d.label = w.kind === "leds" ? "Keyboard" : "Built-in";
            next.push(d);
        }
        const gone = sysDevices.filter(d => !next.includes(d));
        sysDevices = next;
        for (const d of gone)
            d.destroy();
    }

    // `ddcutil detect --terse` (or its normal output): the displays that
    // answer, [{ bus, output, model }]. A block starts with "Display <n>";
    // "Invalid display", "Busy display" (the ddcci driver holds it),
    // "Phantom display", "Removed display" and any other unindented line end
    // it. The output is the DRM connector without its "cardN-" prefix
    // (terse: "DRM connector:", normal: "DRM_connector:"); the model is the
    // middle of the terse "Monitor: MFG:MODEL:SERIAL" or the normal "Model:".
    function parseDetect(text: string): var {
        const found = [];
        let cur = null;
        for (const line of text.split("\n")) {
            if (/^\S/.test(line)) {
                cur = /^Display \d+\s*$/.test(line) ? {
                    bus: "",
                    output: "",
                    model: ""
                } : null;
                if (cur !== null)
                    found.push(cur);
                continue;
            }
            if (cur === null)
                continue;
            let m = /^\s+I2C bus:\s+\/dev\/i2c-(\d+)\s*$/.exec(line);
            if (m) {
                cur.bus = m[1];
                continue;
            }
            m = /^\s+DRM[_ ]connector:\s+(\S+)\s*$/.exec(line);
            if (m) {
                const c = /^card\d+-(.+)$/.exec(m[1]);
                cur.output = c ? c[1] : "";
                continue;
            }
            m = /^\s+Monitor:\s+(.*)$/.exec(line);
            if (m) {
                const parts = m[1].split(":");
                cur.model = parts.length >= 3 ? parts.slice(1, -1).join(":").trim() : m[1].trim();
                continue;
            }
            m = /^\s+Model:\s+(.*?)\s*$/.exec(line);
            if (m)
                cur.model = m[1];
        }
        return found.filter(d => d.bus !== "");
    }

    function detected(code: int, out: string, err: string): void {
        if (code === -1) {
            warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            return;
        }
        if (/not readable and writable|i2c_dev must be loaded|No \/dev\/i2c devices exist/.test(out + "\n" + err))
            warnOnce("i2c", "ddcutil can't reach the monitors (no access to /dev/i2c-*); on NixOS set hardware.i2c.enable = true (the myelin module does), switch and restart myelin (or reboot). External monitors have no slider meanwhile.");
        // Turned off while it ran
        if (!live || !Settings.display.ddc) {
            dropDdc();
            return;
        }
        const found = parseDetect(out);
        const next = [];
        for (const f of found) {
            let d = ddcDevices.find(o => o.name === f.bus);
            if (!d) {
                d = deviceComponent.createObject(root, {
                    kind: "ddc",
                    name: f.bus
                });
            }
            d.output = f.output;
            d.label = f.model || f.output || "Monitor on bus " + f.bus;
            d.readWanted = true;
            next.push(d);
        }
        next.sort((a, b) => Number(a.name) - Number(b.name));
        const gone = ddcDevices.filter(d => !next.includes(d));
        ddcDevices = next;
        for (const d of gone)
            d.destroy();
        for (const d of next)
            kick(d);
        if (hotplugCheck) {
            hotplugCheck = false;
            // A monitor answers DDC a while after it is plugged in
            for (const s of Quickshell.screens) {
                if (s.name !== "" && !devices.some(d => d.output === s.name)) {
                    lateRescan.restart();
                    break;
                }
            }
        }
    }

    // Opening the view reads everything again, but only after the island's
    // open animation: each DDC read starts a ddcutil process, and starting a
    // process forks this (big) process on the UI thread, which made the
    // morph stutter every time (owner 2026-12-12, three monitors). The DDC
    // monitors are then read one after another, not all at once.
    onViewingChanged: {
        ddcStep.stop();
        if (viewing && live)
            viewRefresh.restart();
        else
            viewRefresh.stop();
    }

    Timer {
        id: viewRefresh

        // Longer than the open morph (200 ms) and its content fade
        interval: 300
        onTriggered: {
            for (const d of root.sysDevices)
                root.readSysfs(d);
            root.ddcQueue = root.ddcDevices.slice();
            ddcStep.restart();
        }
    }

    // DDC monitors still to read after opening, one per step
    property var ddcQueue: []

    Timer {
        id: ddcStep

        interval: 120
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const d = root.ddcQueue.shift();
            if (!d) {
                stop();
                return;
            }
            d.readWanted = true;
            root.kick(d);
        }
    }

    // display.ddc turned on or off (after the first scan)
    readonly property bool ddcOn: Settings.display.ddc
    onDdcOnChanged: if (started)
        Qt.callLater(rescanDdc)

    // The display module turned on or off (after the first scan)
    onLiveChanged: {
        if (!live) {
            viewRefresh.stop();
            ddcStep.stop();
        }
        if (started)
            Qt.callLater(rescan);
    }

    // The first scan ran. It waits a turn: created from another binding
    // (the display view's), this singleton's own bindings (config) may not
    // hold their values yet in onCompleted.
    property bool started: false

    Component.onCompleted: Qt.callLater(() => {
        root.started = true;
        root.rescan();
    })

    Connections {
        target: Quickshell

        function onScreensChanged(): void {
            root.hotplugCheck = true;
            lateRescan.stop();
            rescanTimer.restart();
        }
    }

    Timer {
        id: rescanTimer

        interval: 2000
        onTriggered: root.rescan()
    }

    Timer {
        id: lateRescan

        interval: 10000
        onTriggered: root.rescanDdc()
    }

    // The fallback for changes the watch misses
    Timer {
        interval: Math.max(200, root.config.poll)
        repeat: true
        running: root.live && root.config.poll > 0 && root.sysDevices.length > 0
        onTriggered: {
            for (const d of root.sysDevices)
                root.readSysfs(d);
        }
    }

    // Lists the backlights and keyboard lights with their type, max and
    // current value; names last (they are folder names)
    Process {
        id: scan

        // Asked again while running: runs once more afterwards
        property bool again: false

        command: ["sh", "-c", 'for d in "$1"/class/backlight/* "$1"/class/leds/*::kbd_backlight; do [ -r "$d/max_brightness" ] || continue; read -r max < "$d/max_brightness" || continue; case $d in */class/leds/*) k=leds f=brightness t=- ;; *) k=backlight f=actual_brightness t=raw; [ -r "$d/type" ] && read -r t < "$d/type" ;; esac; cur=0; [ -r "$d/$f" ] && read -r cur < "$d/$f"; printf "%s %s %s %s %s\\n" "$k" "$t" "$max" "$cur" "${d##*/}"; done', "sh", root.sysfs]
        onRunningChanged: {
            if (running)
                return;
            root.scanned(scanOut.text);
            if (again) {
                again = false;
                running = true;
            }
        }

        stdout: StdioCollector {
            id: scanOut
        }
    }

    Process {
        id: detect

        property int code: -1

        command: ["ddcutil", "--terse", "detect"]
        onStarted: code = -1
        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            root.detected(code, detectOut.text, detectErr.text);
            code = -1;
            // Jobs held meanwhile, and a detect asked for meanwhile
            if (root.detectWanted)
                root.tryDetect();
            for (const d of root.ddcDevices)
                root.kick(d);
        }

        stdout: StdioCollector {
            id: detectOut
        }
        stderr: StdioCollector {
            id: detectErr
        }
    }
}
