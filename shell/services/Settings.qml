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
// overrides from the settings page (in ~/.local/state/myelin/, not built yet).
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
// each a Key: default, rule, docs and old-key link in one place. `schema`
// joins them into `defaults`, `rules` and `oldKeys`.
// A module owns the first words of its keys (ModuleSpec.prefixes) and
// bar.<one of its bar parts>.*: no core key and no other module has them.
// Every module gets <name>.enable (true unless it declares that key
// itself; see also statesOff()). A module key that breaks a rule is left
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

    // The modules CoreSettings.statesV1 names (see statesOff())
    readonly property var statesModules: Array.from(Modules.all).filter(m => CoreSettings.statesV1.includes(m.name))

    // The sets of names an `among` rule takes: every view; the names
    // island.states takes (the views it turns on and statesModules); the
    // bar's parts
    readonly property var sets: ({
            views: Views.ids,
            states: Views.coreIds.concat(statesModules.map(m => m.name)),
            barParts: Array.from(barParts)
        })

    // Keys of earlier versions are still read while set (not at their
    // default). While one is set, apply() warns, and the value it stands for
    // wins over the key that replaced it (replacedBy): map(old value), or the
    // old value itself without map, is written there in `values`. An old key
    // with `resolve` stands for only a part of replacedBy (one peek kind's
    // duration): nothing is written, its reader asks resolved(key).
    //
    // Every key's default, rule and old-key link: the core's and the
    // modules' (their manifests' settings). { defaults, rules, oldKeys,
    // problems: what is wrong with a key, one text each }
    readonly property var schema: build(CoreSettings.keys, Modules.all)
    // Every key's default, as a tree
    readonly property var defaults: schema.defaults
    // Every key's rule, by key path
    readonly property var rules: schema.rules
    // Every old key: { key, replacedBy, map, resolve } (see `schema`)
    readonly property var oldKeys: schema.oldKeys

    // What the user's file set, as parsed (for the settings page later)
    property var file: ({})
    // What each system file set, as parsed, by path ({} while it is missing)
    property var systemFiles: ({})
    // The defaults with each layer's valid values merged over them, and the
    // value of each old key that is set written over its replacedBy
    property var values: merge(defaults, {}, "", [])
    // Set once every file had its first read; until then a read only stores
    // its layer, so the start merges and warns once
    property bool started: false

    readonly property string mainOutput: values.outputs.main
    readonly property var palette: values.palette
    readonly property var fonts: values.fonts
    readonly property var theme: values.theme
    readonly property var islandStates: values.island.states
    readonly property var hover: values.island.hover
    readonly property int islandCloseDelay: values.island.closeDelay
    readonly property bool islandRestoreFocus: values.island.restoreFocus
    readonly property var peek: values.peek
    // ms each level peek stays, by kind: peek.hold.level, or an old
    // island.peek.<kind> (an old key with its share of it) that is still set
    readonly property var peekDurations: {
        const out = {};
        for (const o of oldKeys.filter(x => x.resolve && x.replacedBy === "peek.hold.level"))
            out[o.key.split(".").pop()] = resolved(o.key);
        return out;
    }
    readonly property string islandSeparator: values.island.separator
    readonly property bool islandShadow: values.island.shadow
    readonly property real islandOpacity: values.island.opacity
    readonly property real islandRadius: values.island.radius
    readonly property real islandScale: values.island.scale
    readonly property string islandMotion: values.island.motion
    readonly property real islandSpeed: values.island.speed
    readonly property bool fullscreenHide: values.island.fullscreen.hide
    // peek.fullscreen (an old island.fullscreen.notifications that is still
    // set is written there)
    readonly property string peekFullscreen: values.peek.fullscreen
    readonly property var bar: values.bar
    readonly property var workspaces: values.workspaces
    readonly property var clock: values.clock
    readonly property var dock: values.dock
    // The dock's sections as the dock shows them: dock.sections, else
    // dock.items as one section, else the registry's groups
    readonly property var dockSections: dock.sections.length > 0 ? dock.sections : dock.items.length > 0 ? [
            {
                name: "items",
                items: dock.items
            }
        ] : Views.sections
    readonly property var tray: values.tray
    readonly property var battery: values.battery
    readonly property var notifications: values.notifications
    readonly property var launcher: values.launcher
    readonly property var clipboard: values.clipboard
    readonly property var wallpaper: values.wallpaper
    readonly property var display: values.display
    readonly property var brightness: values.brightness
    readonly property var lock: values.lock
    readonly property var idle: values.idle

    // The user's file
    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/myelin/settings.json"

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
    function valueIn(tree: var, key: string): var {
        return key.split(".").reduce((o, k) => o === undefined ? undefined : o[k], tree);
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

    // Whether a tree of settings has a key away from its default
    function isSet(tree: var, key: string): bool {
        const v = valueIn(tree, key);
        const d = defaultAt(key);
        return typeof v === "object" && v !== null ? JSON.stringify(v) !== JSON.stringify(d) : v !== d;
    }

    // The value an old key stands for: while it is set, resolve(old value,
    // values) for one with `resolve`; otherwise the value of the key that
    // replaced it (where a set one without `resolve` is written)
    function resolved(key: string): var {
        const o = oldKeys.find(x => x.key === key);
        return o.resolve && isSet(values, key) ? o.resolve(valueAt(key), values) : valueAt(o.replacedBy);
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
        const olds = [];
        const problems = [];
        // The module that owns each first word (or bar.<part>)
        const owner = {};
        // Old keys go in after every other key, so replacedBy can name any
        const later = [];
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
            return true;
        };
        // An old key's replacedBy names a key that is not an old one
        const replaces = k => {
            const target = valueIn(defs, k.replacedBy);
            return target !== undefined && kind(target) !== "object" && !olds.concat(later.map(x => x.key)).some(x => x.key === k.replacedBy);
        };
        const old = k => ({
                key: k.key,
                replacedBy: k.replacedBy,
                map: typeof k.map === "function" ? k.map : undefined,
                resolve: typeof k.resolve === "function" ? k.resolve : undefined
            });
        // The core's keys in their order, old ones in place (the order of
        // `defaults`, so of the warnings too)
        const sayCore = text => problems.push(`core: ${text}`);
        const coreOld = Array.from(core).filter(k => add(k, ruleOf(k), sayCore) && k.replacedBy);
        for (const k of coreOld) {
            if (replaces(k))
                olds.push(old(k));
            else
                sayCore(`key ${k.key} is replaced by ${k.replacedBy}, which is no key (or an old one)`);
        }
        // What the core owns: its first words, bar.<its keys> and bar.<its
        // parts> (coreBarParts)
        const coreWords = Object.keys(defs);
        const coreBar = Object.keys(defs.bar ?? {});
        for (const m of modules) {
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
            else if (!own || typeof own.value !== "boolean")
                keys.unshift({
                    key: enable,
                    value: true
                });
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
                else if (k.replacedBy)
                    later.push({
                        say: say,
                        key: k,
                        rule: rule
                    });
                else
                    add(k, rule, say);
            }
        }
        for (const o of later) {
            const k = o.key;
            if (!replaces(k))
                o.say(`key ${k.key} is replaced by ${k.replacedBy}, which is no key (or an old one)`);
            else if (add(k, o.rule, o.say))
                olds.push(old(k));
        }
        return {
            defaults: defs,
            rules: rules,
            oldKeys: olds,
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

    // Stores `text` as the user's layer; false when it isn't a settings object
    function readUser(text: string): bool {
        const parsed = parse(text, path);
        if (parsed === null)
            return false;
        file = parsed;
        return true;
    }

    // Stores `text` as the layer of the system file at `p`; null: the file is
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

    // Merges once after the reads of this turn of the event loop (a reload
    // of every file warns once, not once per file)
    function schedule(): void {
        if (started)
            Qt.callLater(apply);
    }

    // Merges the layers into `values`, warning about each problem with the
    // file it is in
    function apply(): void {
        if (!started)
            return;
        let v = merge(defaults, {}, "", []);
        let below = "the default";
        for (const p of systemPaths) {
            const layer = systemFiles[p] ?? {};
            if (Object.keys(layer).length === 0)
                continue;
            v = mergeLayer(v, layer, p, below);
            below = "the system settings or the default";
        }
        const ignored = [];
        const layers = systemPaths.map(p => systemFiles[p] ?? {}).concat([file]);
        values = statesOff(replaceOld(mergeLayer(v, file, path, below), ignored), layers);
        if (values.dock.sections.length > 0 && values.dock.items.length > 0)
            console.warn("settings: dock.items is ignored while dock.sections is set (dock.items is the old form of the dock)");
        if (values.theme.source === "palette" && values.theme.mode !== "auto")
            console.warn(`settings: theme.mode "${values.theme.mode}" has no effect with theme.source "palette" (the palette's own colours are used)`);
        for (const o of oldKeys) {
            if (isSet(values, o.key) && !ignored.includes(o.key))
                console.warn(`settings: ${o.key} is an old key, use ${o.replacedBy} (while it is set, it wins)`);
        }
    }

    function mergeLayer(base: var, layer: var, name: string, below: string): var {
        const found = [];
        const out = merge(base, layer, "", found);
        for (const p of found)
            console.warn(p.name !== undefined ? `settings: ${dropText(p)} (in ${name})` : p.unknown ? `settings: unknown key ${p.key}, ignored (in ${name})` : `settings: ${p.key} ${p.text}; using ${below} (in ${name})`);
        return out;
    }

    // `v` (merged settings, changed in place) with the value each old key
    // that is set stands for written over the key that replaced it, unless
    // it has `resolve` (see `schema`). An old key whose value that key
    // doesn't take is ignored, with a warning; its path goes into `ignored`.
    function replaceOld(v: var, ignored: var): var {
        for (const o of oldKeys) {
            if (o.resolve || !isSet(v, o.key))
                continue;
            const old = valueIn(v, o.key);
            const want = defaultAt(o.replacedBy);
            const mapped = o.map ? o.map(old) : old;
            const r = kind(mapped) === kind(want) ? vet(rules[o.replacedBy] ?? {}, want, mapped) : {
                problem: `gives ${kind(mapped)}`
            };
            if (r.problem !== "") {
                console.warn(`settings: ${o.key} reads as a value ${o.replacedBy} doesn't take (${r.problem}); ignored`);
                ignored.push(o.key);
                continue;
            }
            const words = o.replacedBy.split(".");
            valueIn(v, words.slice(0, -1).join("."))[words[words.length - 1]] = r.value;
        }
        return v;
    }

    // `v` (merged settings, changed in place) with island.states' rule for
    // statesModules applied (the island.states Key's doc in CoreSettings):
    // <module>.enable false where it turns one off. `layers`: the files'
    // settings objects; a file holds a key when it holds a value the key
    // takes (one refused with a warning counts as unset).
    function statesOff(v: var, layers: var): var {
        const holds = key => layers.some(l => {
            const x = key.split(".").reduce((o, w) => kind(o) === "object" ? o[w] : undefined, l);
            return x !== undefined && !review(key.split(".").reduceRight((o, w) => ({
                            [w]: o
                        }), x)).some(p => p.key === key && p.text !== undefined);
        });
        if (!holds("island.states"))
            return v;
        for (const m of statesModules) {
            const key = m.enableKey;
            if (v.island.states.includes(m.name) || kind(valueIn(v, key)) !== "boolean" || holds(key))
                continue;
            const words = key.split(".");
            valueIn(v, words.slice(0, -1).join("."))[words[words.length - 1]] = false;
        }
        return v;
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

    // The first read of every file (blocking), then the first merge
    function readAll(): void {
        for (const p of schema.problems)
            console.warn(`settings: ${p}`);
        view.text();
        for (const v of systemViews.instances)
            v.text();
        started = true;
        apply();
    }

    Component.onCompleted: readAll()

    // myelin ipc call settings reload
    // Re-reads every file, for changes the file watch misses (a replaced
    // symlink, a folder created after the shell started); the Nix modules
    // call it after a switch.
    IpcHandler {
        target: "settings"

        function reload(): void {
            view.reload();
            for (const v of systemViews.instances)
                v.reload();
        }
    }
}
