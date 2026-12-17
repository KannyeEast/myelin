pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.generated
import qs.registry

// Runtime settings from settings files, reloaded on change.
//
// Layers, later ones win: the keys' defaults < the system files
// (myelin/settings.json in each $XDG_CONFIG_DIRS folder, else
// /etc/xdg/myelin/settings.json; the NixOS module writes that one) < the
// user's file ($XDG_CONFIG_HOME/myelin/settings.json, else
// ~/.config/myelin/settings.json; hand-written or by home-manager) <
// the settings page's changes, overrides.json in the state folder
// ($XDG_STATE_HOME/myelin, else ~/.local/state/myelin). The settings files
// merge first (`below`); the overrides go over them (`values`), unless a
// settings file sets settings.overrides to false: then overrides.json is
// ignored. Keys marked fileOnly (settings.*) are taken from the files only.
// All of them use the same keys. Every file is optional and may set only some
// keys; every key has a default. Objects merge key by key, anything else
// replaces. A value of the wrong type, an invalid colour, a value outside its
// allowed ones (`rules`) or an unknown key is reported with a warning naming
// its file, and the value of the layers below is used instead. A name in a
// list of ids (views, bar parts: an `among` rule) that none has is left out
// of the list with a warning; the rest of the list stays.
//
// The keys are the core's (registry/CoreSettings.qml) and the modules'
// (each manifest's `settings`; generated/Modules.qml lists the manifests),
// each a Key: default, rule and docs in one place. `schema` joins them into
// `defaults` and `rules`.
// A module owns the first words of its keys (ModuleSpec.prefixes) and
// bar.<one of its bar parts>.*: no core key and no other module has them.
// Every module gets <name>.enable (true unless it declares that key
// itself). A module key that breaks a rule is left
// out, with a warning at start (`schema.problems`); so is a core key's (none
// should be).
Singleton {
    id: root

    // What the bar's zones can hold (bar.left, bar.center, bar.right): the
    // core's parts and the modules' (registry/BarParts.qml), a module's also
    // while it is off
    readonly property list<string> barParts: BarParts.names
    // The core's parts alone: no module may claim bar.<one of them>.*
    readonly property list<string> coreBarParts: BarParts.coreNames

    // The sets of names an `among` rule takes: every view; the bar's parts
    readonly property var sets: ({
            views: Views.ids,
            barParts: Array.from(barParts)
        })

    // Every key's default and rule: the core's and the modules' (their
    // manifests' settings). { defaults, rules, fileOnly: the keys only a
    // settings file sets, entries, problems: what is wrong with a key, one
    // text each }
    readonly property var schema: build(CoreSettings.keys, Modules.all)
    // Every key's default, as a tree
    readonly property var defaults: schema.defaults
    // Every key's rule, by key path
    readonly property var rules: schema.rules
    // Every key the schema took, in its order (the core's, then each
    // module's, its <name>.enable first), for the settings page and the
    // README's key reference: { key, module ("" for the core's), label, doc,
    // unit, step (0: none given), integer, advanced, fileOnly }. A module's derived
    // <name>.enable is labelled with its first panel's title.
    readonly property var entries: schema.entries

    // What the user's file set, as parsed (the settings page reads it)
    property var file: ({})
    // What each system file set, as parsed, by path ({} while it is missing)
    property var systemFiles: ({})
    // The defaults with the settings files' valid values merged over them
    // (`values` without the overrides)
    property var below: merge(defaults, {}, "", [])
    // `below` with the overrides' valid values merged over it
    property var values: merge(defaults, {}, "", [])
    // Set once every file had its first read; until then a read only stores
    // its layer, so the start merges and warns once
    property bool started: false
    // A settings file was read since the last merge (`schedule`)
    property bool filesDue: false
    // What the layers got wrong, by key path, for the settings page: the
    // topmost layer's refused value as { path (its file), value, text (as
    // warned) }, or the names it left out of an id list as { path, names }.
    // A layer above that holds a value the key takes clears it. Unknown keys
    // are only logged.
    property var issues: ({})
    // The settings files' part of `issues` (the overrides' is added over it)
    property var fileIssues: ({})

    readonly property string mainOutput: values.island.output
    readonly property var palette: values.palette
    readonly property var fonts: values.fonts
    readonly property var theme: values.theme
    readonly property var hover: values.island.hover
    readonly property int islandCloseDelay: values.island.closeDelay
    readonly property var peek: values.peek
    readonly property string islandSeparator: values.island.separator
    readonly property bool islandShadow: values.island.shadow
    readonly property real islandOpacity: values.island.opacity
    readonly property real islandRadius: values.island.radius
    readonly property real islandScale: values.island.scale
    readonly property string islandMotion: values.island.motion
    readonly property real islandSpeed: values.island.speed
    readonly property bool fullscreenHide: values.island.fullscreen.hide
    readonly property string peekFullscreen: values.peek.fullscreen
    readonly property var bar: values.bar
    readonly property var workspaces: values.workspaces
    readonly property var clock: values.clock
    readonly property var dock: values.dock
    // The dock's sections as the dock shows them: dock.sections, else the
    // registry's groups
    readonly property var dockSections: dock.sections.length > 0 ? dock.sections : Views.sections
    readonly property var battery: values.battery
    readonly property var notifications: values.notifications
    readonly property var launcher: values.launcher
    readonly property var clipboard: values.clipboard
    readonly property var wallpaper: values.wallpaper
    readonly property var display: values.display
    readonly property var lock: values.lock
    readonly property var idle: values.idle

    // The user's file
    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/myelin/settings.json"

    // The state folder, as lib/Paths names it (Settings can't import qs.lib:
    // the settings check loads it without lib/)
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"
    // The settings page's changes: a settings object like settings.json,
    // only the keys the page changed
    readonly property string overridesPath: stateDir + "/overrides.json"
    // What overrides.json holds, as parsed ({} while it is missing); kept
    // also while it is ignored
    property var overrides: ({})
    // Why overrides.json can't be used ("is not valid JSON", "can't be read:
    // permission denied", ...), or "": its last good parse is kept and
    // nothing writes over it
    property string overridesProblem: ""
    readonly property bool overridesBroken: overridesProblem !== ""
    // Whether overrides.json applies: settings.overrides of the settings
    // files (the overrides can't set it)
    readonly property bool overridesOn: below.settings.overrides
    // Why the last write of overrides.json failed, or "" (the change still
    // holds in memory until the shell restarts)
    property string saveError: ""
    // The state folder was made (0700) before the first write
    property bool folderMade: false
    // The texts of overrides.json this shell holds already: the last one it
    // took from the file and those it wrote since. A read of one of them is
    // its own save or a stale one (the watch's read of an older save can
    // arrive after a newer save): it merges nothing.
    property var knownTexts: []
    // The overrides changed since the last write
    property bool unsaved: false
    // A write is under way: the next one waits for it (two at once can
    // land out of order)
    property bool saving: false
    // overrides.json is watched again since this shell's first write
    property bool watching: false
    // overrides.json was written (the page and the tests)
    signal overridesSaved

    // The system files, lowest priority first. XDG_CONFIG_DIRS lists the most
    // important folder first, so it is read backwards; unset or empty, it is
    // /etc/xdg. Relative folders are skipped (as the XDG spec says), a folder
    // listed twice counts once at its more important place, and the user's
    // own file is never a system file too.
    readonly property list<string> systemPaths: {
        const dirs = (Quickshell.env("XDG_CONFIG_DIRS") || "/etc/xdg").split(":");
        const out = [];
        for (const dir of dirs) {
            const p = dir.replace(/\/+$/, "") + "/myelin/settings.json";
            if (dir.startsWith("/") && p !== path && !out.includes(p))
                out.push(p);
        }
        return out.reverse();
    }

    function kind(v: var): string {
        return v === null ? "null" : Array.isArray(v) ? "array" : typeof v;
    }

    // Merges `over` into a fresh copy of `def`, key by key: objects merge,
    // anything else replaces. `def` has every key of `defaults` (the defaults
    // or an earlier layer's merge), so a bad value in `over` falls back to
    // `def`'s. `prefix` is the key path. Each problem goes into `found` as
    // { key, text } or { key, unknown: true }, each name left out of an id
    // list as { key, name }. Arrays are copied, so no one can change the
    // defaults through `values`.
    function merge(def: var, over: var, prefix: string, found: var): var {
        for (const k of Object.keys(over)) {
            if (!(k in def))
                found.push({
                    key: prefix + k,
                    unknown: true
                });
        }
        const out = {};
        for (const k of Object.keys(def)) {
            const key = prefix + k;
            const d = def[k];
            const v = over[k];
            const fallback = kind(d) === "object" ? merge(d, {}, key + ".", found) : kind(d) === "array" ? d.slice() : d;
            if (v === undefined) {
                out[k] = fallback;
            } else if (kind(v) !== kind(d)) {
                found.push({
                    key: key,
                    text: `should be ${kind(d)}, not ${kind(v)}`
                });
                out[k] = fallback;
            } else if (kind(d) === "object") {
                out[k] = merge(d, v, key + ".", found);
            } else {
                const r = vet(rules[key] ?? {}, defaultAt(key), v);
                if (r.problem !== "")
                    found.push({
                        key: key,
                        text: r.problem
                    });
                for (const name of r.problem === "" ? r.dropped : [])
                    found.push({
                        key: key,
                        name: name
                    });
                out[k] = r.problem !== "" ? fallback : kind(r.value) === "array" ? r.value.slice() : r.value;
            }
        }
        return out;
    }

    // What merging a settings object over the defaults finds (see merge)
    function review(obj: var): var {
        const found = [];
        merge(defaults, obj, "", found);
        return found;
    }

    // What is wrong in a settings object, one text per problem, or [] when
    // nothing is. A name left out of an id list is no problem (warnings()).
    // The Nix build's settings check (nix/settings-check.nix) runs this over
    // the file it writes and fails on any.
    function problems(obj: var): var {
        if (kind(obj) !== "object")
            return [`should hold an object, not ${kind(obj)}`];
        return review(obj).filter(p => p.name === undefined).map(p => p.unknown ? `unknown key ${p.key}` : `${p.key} ${p.text}`);
    }

    // The names in a settings object's id lists that no view or part has
    // (a module removed since the file was written), one text each: each is
    // left out of its list, the rest of the list stays. The Nix build's
    // settings check prints them and passes.
    function warnings(obj: var): var {
        if (kind(obj) !== "object")
            return [];
        return review(obj).filter(p => p.name !== undefined).map(dropText);
    }

    // The text of a name left out of an id list (an entry of merge's `found`)
    function dropText(p: var): string {
        return `unknown name "${p.name}" in ${p.key}, left out (known: ${sets[rules[p.key].among].join(", ")})`;
    }

    // The value in a tree of settings at a key path like "bar.left"
    // (undefined past a value that isn't an object)
    function valueIn(tree: var, key: string): var {
        return key.split(".").reduce((o, w) => kind(o) === "object" ? o[w] : undefined, tree);
    }

    // The value of `defaults` at a key path like "bar.left"
    function defaultAt(key: string): var {
        return valueIn(defaults, key);
    }

    // The value of `values` at a key path like "island.hover.open"
    function valueAt(key: string): var {
        return valueIn(values, key);
    }

    // Whether a boolean setting is on (a missing key is off)
    function isOn(key: string): bool {
        return valueAt(key) === true;
    }

    // Whether a module (by name) is on: its enable key (ModuleSpec.enableKey);
    // off when no module has the name or the module has no such key
    function moduleOn(name: string): bool {
        const m = Array.from(Modules.all).find(x => x.name === name);
        return m !== undefined && isOn(m.enableKey);
    }

    // `v`, a value of the default's kind, under `rule` (`def`: the default):
    // { value, dropped, problem }. An array's items must be of the kind of
    // the default's items, or strings for a list of `among` names (an
    // earlier layer's empty array doesn't turn that off); its names outside its `among` set are taken out of `value` (each
    // named once in `dropped`) before `each`, `whole` and `nonEmpty` look at
    // it. `problem` is what is wrong, or "".
    function vet(rule: var, def: var, v: var): var {
        const out = {
            value: v,
            dropped: [],
            problem: ""
        };
        if (kind(v) === "array") {
            const d = def ?? [];
            // Names of an `among` set are strings, also with an empty default
            const want = rule.element ?? (rule.among && !rule.field ? "string" : d.length > 0 ? kind(d[0]) : "");
            const bad = want === "" ? -1 : v.findIndex(x => kind(x) !== want);
            if (bad >= 0) {
                out.problem = `should hold only ${want} values, not ${kind(v[bad])}`;
                return out;
            }
            if (rule.among) {
                const set = sets[rule.among];
                const known = x => {
                    if (typeof x !== "string" || set.includes(x))
                        return true;
                    if (!out.dropped.includes(x))
                        out.dropped.push(x);
                    return false;
                };
                const f = rule.field;
                out.value = !f ? v.filter(known) : v.map(s => kind(s) === "object" && Array.isArray(s[f]) ? Object.assign({}, s, {
                        [f]: s[f].filter(known)
                    }) : s);
            }
            const items = out.value;
            for (let i = 0; rule.each && i < items.length && out.problem === ""; i++) {
                const problem = rule.each(items[i]);
                if (problem !== "")
                    out.problem = `item ${i + 1}: ${problem}`;
            }
            if (out.problem === "" && rule.whole)
                out.problem = rule.whole(items);
            if (out.problem === "" && rule.nonEmpty && items.length === 0)
                out.problem = "should not be empty";
            return out;
        }
        if (rule.oneOf && !rule.oneOf.includes(v))
            out.problem = `should be one of ${rule.oneOf.map(x => `"${x}"`).join(", ")}, not "${v}"`;
        else if (rule.min !== undefined && v < rule.min)
            out.problem = `should be at least ${rule.min}, not ${v}`;
        else if (rule.max !== undefined && v > rule.max)
            out.problem = `should be at most ${rule.max}, not ${v}`;
        else if (rule.integer && !Number.isInteger(v))
            out.problem = `should be a whole number, not ${v}`;
        else if (rule.pattern && !rule.pattern.test(v))
            out.problem = `should look like ${rule.hint}, not "${v}"`;
        else if (rule.color && !isColor(v))
            out.problem = `is not a colour: ${v}`;
        return out;
    }

    // A Key's rule, as a `rules` entry
    function ruleOf(k: var): var {
        const rule = {};
        if ((k.oneOf ?? []).length > 0)
            rule.oneOf = Array.from(k.oneOf);
        for (const f of ["min", "max", "pattern", "each", "whole"]) {
            if (k[f] !== undefined && k[f] !== null)
                rule[f] = k[f];
        }
        for (const f of ["integer", "nonEmpty", "color", "element", "hint", "among", "field"]) {
            if (k[f])
                rule[f] = k[f];
        }
        return rule;
    }

    // The schema (see `schema`): the core's keys (a list of Key), then each
    // module's, checked
    function build(core: var, modules: var): var {
        const defs = {};
        const rules = {};
        const problems = [];
        // The keys only a settings file sets (Key.fileOnly)
        const fileOnly = [];
        const entries = [];
        // The module whose keys are being added ("" for the core)
        let module = "";
        // The module that owns each first word (or bar.<part>)
        const owner = {};
        const word = /^[A-Za-z][A-Za-z0-9_]*$/;
        // Puts a key into defs and rules once its default passes its rule
        // and its path is free; false (with a problem) when not
        const add = (k, rule, say) => {
            const r = vet(rule, k.value, k.value);
            if (r.problem !== "" || r.dropped.length > 0) {
                say(`key ${k.key}: its default ${r.problem !== "" ? r.problem : "names " + r.dropped.map(x => `"${x}"`).join(", ") + ", not in its set"}`);
                return false;
            }
            const words = k.key.split(".");
            let o = defs;
            for (let i = 0; i < words.length - 1; i++) {
                if (!(words[i] in o))
                    o[words[i]] = {};
                else if (kind(o[words[i]]) !== "object") {
                    say(`key ${k.key} is inside key ${words.slice(0, i + 1).join(".")}`);
                    return false;
                }
                o = o[words[i]];
            }
            const last = words[words.length - 1];
            if (last in o) {
                say(`key ${k.key} is declared twice (or holds other keys)`);
                return false;
            }
            o[last] = kind(k.value) === "array" ? JSON.parse(JSON.stringify(k.value)) : k.value;
            rules[k.key] = rule;
            if (k.fileOnly === true)
                fileOnly.push(k.key);
            entries.push({
                key: k.key,
                module: module,
                label: k.label ?? "",
                doc: k.doc ?? "",
                unit: k.unit ?? "",
                step: k.step ?? 0,
                integer: k.integer === true,
                advanced: k.advanced === true,
                fileOnly: k.fileOnly === true
            });
            return true;
        };
        // The core's keys in their order (the order of `defaults`, so of the
        // warnings too)
        const sayCore = text => problems.push(`core: ${text}`);
        for (const k of Array.from(core))
            add(k, ruleOf(k), sayCore);
        // What the core owns: its first words, bar.<its keys> and bar.<its
        // parts> (coreBarParts)
        const coreWords = Object.keys(defs);
        const coreBar = Object.keys(defs.bar ?? {});
        for (const m of modules) {
            module = m.name;
            const say = text => problems.push(`module ${m.name}: ${text}`);
            const prefixes = Array.from(m.prefixes);
            // What it owns, and what it asked for but can't have
            const roots = [];
            const refused = [];
            const claim = (root, core) => {
                if (roots.includes(root) || refused.includes(root))
                    return;
                if (core)
                    say(`${root} belongs to the core settings; its keys under it are left out`);
                else if (owner[root] !== undefined)
                    say(`${root} is module ${owner[root]}'s too; its keys under it are left out`);
                else
                    owner[root] = m.name;
                (owner[root] === m.name ? roots : refused).push(root);
            };
            for (const p of prefixes) {
                if (word.test(p))
                    claim(p, coreWords.includes(p));
                else
                    say(`prefix "${p}" is not one word`);
            }
            for (const part of Array.from(m.barParts))
                claim("bar." + part.name, coreBar.includes(part.name) || coreBarParts.includes(part.name));
            const keys = Array.from(m.settings);
            const enable = m.enableKey;
            const own = keys.find(k => k.key === enable);
            if (own && typeof own.value !== "boolean") {
                say(`${enable} should be a boolean`);
                keys.splice(keys.indexOf(own), 1);
            }
            if (!prefixes.includes(m.name))
                say(`its prefixes leave out its name, so it has no ${enable}`);
            else if (!own || typeof own.value !== "boolean") {
                const panel = Array.from(m.panels)[0];
                keys.unshift({
                    key: enable,
                    value: true,
                    label: panel?.title || m.name.charAt(0).toUpperCase() + m.name.slice(1),
                    doc: `the ${m.name} module; \`false\` turns it off.`
                });
            }
            for (const k of keys) {
                const path = k.key;
                const words = path.split(".");
                const root = words[0] === "bar" && words.length > 2 ? "bar." + words[1] : words[0];
                const rule = ruleOf(k);
                if (words.length < 2 || !words.every(w => word.test(w)))
                    say(`key "${path}" is no key path (words joined by dots)`);
                else if (refused.includes(root))
                    continue;
                else if (!roots.includes(root))
                    say(`key ${path} is outside its prefixes (${prefixes.join(", ")}) and bar.<its bar part>`);
                else if (k.value === undefined || k.value === null)
                    say(`key ${path} has no default (value)`);
                else if (kind(k.value) === "object")
                    say(`key ${path}: a default is a value or a list, not an object`);
                else if (rule.among && !(rule.among in sets))
                    say(`key ${path}: among "${rule.among}" is no set (${Object.keys(sets).join(", ")})`);
                else
                    add(k, rule, say);
            }
        }
        return {
            defaults: defs,
            rules: rules,
            fileOnly: fileOnly,
            entries: entries,
            problems: problems
        };
    }

    function isColor(v: string): bool {
        try {
            Qt.color(v);
            return true;
        } catch (e) {
            return false;
        }
    }

    // The text of a file as a settings object, or null (with a warning) when
    // it isn't one
    function parse(text: string, name: string): var {
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (e) {
            // Also an empty file, which an editor may leave for a moment while saving
            console.warn(`settings: ${name} is not valid JSON (${e.message}); keeping its last good settings`);
            return null;
        }
        if (kind(parsed) !== "object") {
            console.warn(`settings: ${name} should hold an object, not ${kind(parsed)}; keeping its last good settings`);
            return null;
        }
        return parsed;
    }

    // Takes `text` as the user's file and merges at once (the gallery loads
    // its scenarios' settings through this)
    function load(text: string): void {
        if (readUser(text))
            apply();
    }

    // Takes `text` as overrides.json and merges it at once, in memory only:
    // nothing is written (the gallery and the tests)
    function loadOverrides(text: string): void {
        if (readOverrides(text))
            applyOverrides(true);
    }

    // Stores `text` as the user's layer; false when it isn't a settings object
    function readUser(text: string): bool {
        const parsed = parse(text, path);
        if (parsed === null)
            return false;
        file = parsed;
        return true;
    }

    // Stores `text` as the system file at `p`'s layer; null: the file is
    // missing
    function readSystem(p: string, text: var): void {
        const parsed = text === null ? {} : parse(text, p);
        if (parsed === null)
            return;
        const files = Object.assign({}, systemFiles);
        files[p] = parsed;
        systemFiles = files;
        schedule();
    }

    // Stores `text` as the overrides layer; false when it isn't a settings
    // object (overridesProblem: the last good parse stays)
    function readOverrides(text: string): bool {
        const parsed = parse(text, overridesPath);
        if (parsed === null) {
            let problem = "is not valid JSON";
            try {
                JSON.parse(text);
                problem = "doesn't hold a settings object";
            } catch (e) {}
            overridesProblem = problem;
            return false;
        }
        overridesProblem = "";
        overrides = parsed;
        return true;
    }

    // overrides.json as read from the disk: merges when what it holds changed.
    // A text the shell holds already (knownTexts) merges nothing, and so does
    // a read while a write is under way: the write lands after it and wins
    // (taking the read would leave the shell holding other values than the
    // file).
    function takeOverrides(text: string): void {
        if (saving || knownTexts.includes(text))
            return;
        knownTexts = [text];
        const before = JSON.stringify(overrides);
        if (readOverrides(text) && JSON.stringify(overrides) !== before)
            scheduleOverrides();
    }

    // overrides.json couldn't be read: missing is an empty layer; any other
    // error keeps the last good parse and marks it broken, so nothing
    // writes over a file that wasn't read
    function overridesFailed(error: int): void {
        if (error !== FileViewError.FileNotFound) {
            console.warn(`settings: ${overridesPath} can't be read (${FileViewError.toString(error)}); keeping its last good settings`);
            overridesProblem = error === FileViewError.PermissionDenied ? "can't be read: permission denied" : error === FileViewError.NotAFile ? "is not a file" : `can't be read (${FileViewError.toString(error)})`;
            return;
        }
        overridesProblem = "";
        knownTexts = [];
        if (Object.keys(overrides).length > 0) {
            overrides = {};
            scheduleOverrides();
        }
    }

    // A settings file changed: merges once after the reads of this turn of
    // the event loop (a reload of every file warns once, not once per file)
    function schedule(): void {
        if (!started)
            return;
        filesDue = true;
        Qt.callLater(applyDue);
    }

    // overrides.json changed: merges the overrides again (after the files,
    // when they changed in the same turn)
    function scheduleOverrides(): void {
        if (started)
            Qt.callLater(applyDue);
    }

    function applyDue(): void {
        if (filesDue)
            apply();
        else
            applyOverrides(true);
    }

    // Merges the settings files into `below`, warning about each problem
    // with the file it is in, then the overrides over them (applyOverrides)
    function apply(): void {
        if (!started)
            return;
        filesDue = false;
        let v = merge(defaults, {}, "", []);
        let under = "the default";
        const found = {};
        for (const p of systemPaths) {
            const layer = systemFiles[p] ?? {};
            if (Object.keys(layer).length === 0)
                continue;
            v = mergeLayer(v, layer, p, under, true, found);
            under = "the system settings or the default";
        }
        below = mergeLayer(v, file, path, under, true, found);
        fileIssues = found;
        applyOverrides(true);
    }

    // Merges overrides.json over `below` into `values`, unless the settings
    // files turn it off (settings.overrides false). `warn`: warns about its
    // problems with its path; a change from the page or IPC is checked before
    // it is stored and merges without (the other keys warned at their read).
    function applyOverrides(warn: bool): void {
        if (!started)
            return;
        const was = values.theme;
        let next = below;
        const found = Object.assign({}, fileIssues);
        if (!below.settings.overrides) {
            if (warn && Object.keys(overrides).length > 0)
                console.warn(`settings: settings.overrides is false (in ${sourceOf("settings.overrides")}); ignoring ${overridesPath}`);
        } else {
            const layer = withoutFileOnly(overrides, warn);
            next = mergeLayer(below, layer, overridesPath, "the settings files or the default", warn, found);
        }
        issues = found;
        values = next;
        if (next.theme.source === "palette" && next.theme.mode !== "auto" && (warn || was.source !== next.theme.source || was.mode !== next.theme.mode))
            console.warn(`settings: theme.mode "${next.theme.mode}" has no effect with theme.source "palette" (the palette's own colours are used)`);
    }

    // `layer` without the keys only a settings file sets (schema.fileOnly),
    // each one it held warned when `warn`: the overrides can't turn off the
    // page that writes them
    function withoutFileOnly(layer: var, warn: bool): var {
        let out = layer;
        for (const key of schema.fileOnly) {
            const words = key.split(".");
            const last = words.pop();
            if (out === layer)
                out = JSON.parse(JSON.stringify(layer));
            const parent = valueIn(out, words.join("."));
            if (kind(parent) !== "object" || !(last in parent))
                continue;
            if (warn)
                console.warn(`settings: ${key} is read from the settings files only; ignored (in ${overridesPath})`);
            delete parent[last];
        }
        return out;
    }

    // Merges `layer` (the file `name`) over `base`; `warn`: warns about each
    // problem; `into` (an `issues` object, by key path) takes them: each
    // problem replaces a lower layer's, a value the key takes clears it
    function mergeLayer(base: var, layer: var, name: string, below: string, warn: bool, into: var): var {
        const found = [];
        const out = merge(base, layer, "", found);
        const bad = found.map(p => p.key);
        for (const key of keysIn(layer, "")) {
            if (key in rules && !bad.includes(key))
                delete into[key];
        }
        for (const p of found) {
            if (warn)
                console.warn(p.name !== undefined ? `settings: ${dropText(p)} (in ${name})` : p.unknown ? `settings: unknown key ${p.key}, ignored (in ${name})` : `settings: ${p.key} ${p.text}; using ${below} (in ${name})`);
            if (p.unknown)
                continue;
            if (p.name === undefined)
                into[p.key] = {
                    path: name,
                    value: valueIn(layer, p.key),
                    text: p.text
                };
            else if (into[p.key]?.names && into[p.key].path === name)
                into[p.key].names.push(p.name);
            else
                into[p.key] = {
                    path: name,
                    names: [p.name]
                };
        }
        return out;
    }

    // The key paths a settings object holds (its leaves), in its order
    function keysIn(tree: var, prefix: string): var {
        let out = [];
        for (const k of Object.keys(tree)) {
            const v = tree[k];
            out = kind(v) === "object" ? out.concat(keysIn(v, prefix + k + ".")) : out.concat([prefix + k]);
        }
        return out;
    }

    // Whether overrides.json gives `key` its value: it applies, holds a value
    // the key takes, and the key isn't one only the files set
    function isOverridden(key: string): bool {
        return below.settings.overrides && !schema.fileOnly.includes(key) && holdsIn(overrides, key);
    }

    // The system file that gives `key` its value (the most important one
    // that holds it), or ""
    function systemOf(key: string): string {
        const paths = Array.from(systemPaths);
        for (let i = paths.length - 1; i >= 0; i--) {
            if (holdsIn(systemFiles[paths[i]] ?? {}, key))
                return paths[i];
        }
        return "";
    }

    // The layer `key`'s value comes from: "override", "user", "system"
    // (systemOf names the file) or "default"
    function layerOf(key: string): string {
        if (isOverridden(key))
            return "override";
        if (holdsIn(file, key))
            return "user";
        return systemOf(key) !== "" ? "system" : "default";
    }

    // Where `key`'s value comes from, as the log names it: a file's path or
    // "the default"
    function sourceOf(key: string): string {
        switch (layerOf(key)) {
        case "override":
            return overridesPath;
        case "user":
            return path;
        case "system":
            return systemOf(key);
        }
        return "the default";
    }

    // Whether a settings object (one layer's file) holds `key`: a value the
    // key takes (one refused with a warning counts as unset); for the
    // settings page's layerOf (which layer a value comes from)
    function holdsIn(layer: var, key: string): bool {
        const x = valueIn(layer, key);
        return x !== undefined && !review(nest(key, x)).some(p => p.key === key && p.text !== undefined);
    }

    FileView {
        id: view

        path: root.path
        // The first read (below) blocks, so the first frame already has the
        // file's values and the main output does not switch after start.
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (root.readUser(text()))
                root.schedule();
        }
        // Missing or deleted file: no user layer, without a warning
        onLoadFailed: {
            root.file = {};
            root.schedule();
        }
    }

    // One watched file per system path, read like the user's
    Variants {
        id: systemViews

        model: root.systemPaths

        FileView {
            required property string modelData

            path: modelData
            blockLoading: true
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: root.readSystem(modelData, text())
            onLoadFailed: root.readSystem(modelData, null)
        }
    }

    // overrides.json, read like the files
    FileView {
        id: overridesView

        path: root.overridesPath
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.takeOverrides(text())
        onLoadFailed: error => root.overridesFailed(error)
        onSaved: {
            root.saving = false;
            root.saveError = "";
            // A file (or folder) missing at the start isn't watched: watch it
            // now that it exists
            if (!root.watching) {
                root.watching = true;
                reload();
            }
            // A change made while it wrote
            root.flush();
            root.overridesSaved();
        }
        onSaveFailed: error => {
            root.saving = false;
            root.saveError = `${root.overridesPath}: ${FileViewError.toString(error)}`;
            console.warn(`settings: can't write ${root.saveError}; the change holds until the shell restarts`);
        }
    }

    // Why `key` can't be set to `value` from the page or IPC, or "": the
    // value is checked like a file's (review), and only a known key the page
    // may change, of a value (not a list), while overrides.json applies and
    // was read
    function refusal(key: string, value: var): string {
        if (!(key in rules))
            return `unknown key ${key}`;
        if (schema.fileOnly.includes(key))
            return `${key} is read from the settings files only`;
        const k = kind(defaultAt(key));
        if (k === "array" || k === "object")
            return `${key} is a list: edit it in the settings file`;
        if (overridesBroken)
            return brokenText();
        if (!below.settings.overrides)
            return `settings.overrides is false (in ${sourceOf("settings.overrides")}): the settings are read-only`;
        const p = review(nest(key, value)).find(x => x.key === key && x.text !== undefined);
        return p === undefined ? "" : `${key} ${p.text}`;
    }

    // Why nothing changes overrides.json while it is broken
    function brokenText(): string {
        return `${overridesPath} ${overridesProblem}: fix or delete it`;
    }

    // `value` at the key path `key` in a fresh settings object
    function nest(key: string, value: var): var {
        return key.split(".").reduceRight((o, w) => ({
                    [w]: o
                }), value);
    }

    // A copy of the settings object `tree` with `key` set to `value`, or
    // taken out (undefined) with the objects that leaves empty
    function edited(tree: var, key: string, value: var): var {
        const out = JSON.parse(JSON.stringify(tree));
        const words = key.split(".");
        const chain = [out];
        for (const w of words.slice(0, -1)) {
            const o = chain[chain.length - 1];
            if (kind(o[w]) !== "object") {
                if (value === undefined)
                    return out;
                o[w] = {};
            }
            chain.push(o[w]);
        }
        const last = words[words.length - 1];
        if (value !== undefined) {
            chain[chain.length - 1][last] = value;
            return out;
        }
        delete chain[chain.length - 1][last];
        for (let i = chain.length - 1; i > 0 && Object.keys(chain[i]).length === 0; i--)
            delete chain[i - 1][words[i - 1]];
        return out;
    }

    // Sets `key` to `value` in overrides.json: "" or why not (refusal). A
    // value equal to the files' (`below`) takes the key out instead, so the
    // file holds only what differs. Applies at once; written soon (`flush`).
    function setOverride(key: string, value: var): string {
        const why = refusal(key, value);
        if (why !== "")
            return why;
        const same = JSON.stringify(valueIn(below, key)) === JSON.stringify(value);
        commit(edited(overrides, key, same ? undefined : value));
        return "";
    }

    // Takes `key` out of overrides.json, also a key no module has any more
    // and while settings.overrides is false: "" or why not
    function resetOverride(key: string): string {
        if (overridesBroken)
            return brokenText();
        commit(edited(overrides, key, undefined));
        return "";
    }

    // Empties overrides.json: "" or why not
    function resetAll(): string {
        if (overridesBroken)
            return brokenText();
        commit({});
        return "";
    }

    // Takes `next` as the overrides, merges it and writes it soon
    function commit(next: var): void {
        if (JSON.stringify(next) === JSON.stringify(overrides))
            return;
        overrides = next;
        unsaved = true;
        applyOverrides(false);
        saveTimer.restart();
    }

    // Writes overrides.json now when it changed (the page calls it when it
    // closes): pretty JSON, keys in the order they were set. The first
    // write waits for the state folder (made 0700).
    function flush(): void {
        saveTimer.stop();
        if (!unsaved || overridesBroken || saving)
            return;
        if (!folderMade) {
            mkdir.running = true;
            return;
        }
        const text = JSON.stringify(overrides, null, 2) + "\n";
        unsaved = false;
        // FileView writes nothing and signals nothing for the text it holds
        // already (a change undone before its write): saving would never end
        if (text === overridesView.text())
            return;
        saving = true;
        knownTexts = knownTexts.concat([text]).slice(-16);
        overridesView.setText(text);
    }

    // A change from IPC: the value as JSON; for a text or enum key also as
    // it is, unless it reads as a JSON string. A missing argument arrives as
    // "undefined" and is refused.
    function setFromText(key: string, text: string): string {
        const why = refusal(key, defaultAt(key));
        if (why !== "")
            return why;
        if (text === "undefined" || text === "")
            return `no value for ${key}`;
        let v;
        try {
            v = JSON.parse(text);
        } catch (e) {
            if (kind(defaultAt(key)) !== "string")
                return `not JSON: ${text}`;
            v = text;
        }
        if (kind(defaultAt(key)) === "string" && kind(v) !== "string")
            v = text;
        return setOverride(key, v);
    }

    Timer {
        id: saveTimer

        interval: 300
        onTriggered: root.flush()
    }

    // Makes the state folder private (0700) before the first write; a
    // folder made by FileView's write would take the umask's mode
    Process {
        id: mkdir

        command: ["sh", "-c", 'umask 077; mkdir -p "$1"', "sh", root.stateDir]
        onExited: code => {
            if (code !== 0) {
                root.saveError = `can't make ${root.stateDir}`;
                console.warn(`settings: ${root.saveError}; the change holds until the shell restarts`);
                return;
            }
            root.folderMade = true;
            root.flush();
        }
    }

    // The first read of every file (blocking), then the first merge
    function readAll(): void {
        for (const p of schema.problems)
            console.warn(`settings: ${p}`);
        view.text();
        for (const v of systemViews.instances)
            v.text();
        overridesView.text();
        started = true;
        apply();
        // Overrides that win over a value a settings file sets: a declared
        // config that doesn't take shows why
        const shadowed = keysIn(overrides, "").filter(k => isOverridden(k) && (holdsIn(file, k) || systemOf(k) !== ""));
        if (shadowed.length > 0)
            console.info(`settings: ${overridesPath} sets ${shadowed.join(", ")}, which win over the settings files`);
    }

    Component.onCompleted: readAll()

    // Re-reads every file (settings reload)
    function reloadAll(): void {
        view.reload();
        for (const v of systemViews.instances)
            v.reload();
        overridesView.reload();
    }

    // myelin ipc call settings <fn>
    IpcHandler {
        target: "settings"

        // Re-reads every file (overrides.json too), for changes the file
        // watch misses (a replaced symlink, a folder created after the shell
        // started); the Nix modules call it after a switch.
        function reload(): void {
            root.reloadAll();
        }
        // A key's value as JSON, a tab, and the layer it comes from
        function get(key: string): string {
            if (!(key in root.rules))
                return `unknown key ${key}`;
            return JSON.stringify(root.valueAt(key)) + "\t" + root.layerOf(key);
        }
        // Sets a key in overrides.json (as the settings page does): "" or why not
        function set(key: string, value: string): string {
            return root.setFromText(key, value);
        }
        // Takes a key out of overrides.json: "" or why not
        function reset(key: string): string {
            return root.resetOverride(key);
        }
        // Empties overrides.json: "" or why not
        function resetAll(): string {
            return root.resetAll();
        }
        // What overrides.json sets: one key, a tab and its JSON per line
        function changes(): string {
            return root.keysIn(root.overrides, "").map(k => k + "\t" + JSON.stringify(root.valueIn(root.overrides, k))).join("\n");
        }
    }
}
