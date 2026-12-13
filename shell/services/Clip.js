.pragma library
.import "Match.js" as Match
.import "../theme/Oklab.js" as Oklab

// The clipboard history's entries (services/Clipboard.qml and the gallery's
// fixture): cliphist's list output parsed into entries with a kind, and the
// search over them. Pure functions over plain values.
//
// Entry: { key ("<db>-<id>"), id, db ("history" | "pinned"), preview (as
// cliphist lists it), text (what the panel shows and search looks at), map
// (text folded, Match.foldMap), kind, and by kind:
// - "image": cliphist's preview of image data. fmt, w, h, size (as cliphist
//   gives it, "212 KiB"); text "png 800 × 500 · 212 KiB".
// - "large": the placeholder clipboard.sh stores for an image over its cap
//   (PLACEHOLDER, the image's type and its size in bytes, "<n>+" when only
//   that much was counted; older placeholders have no size). fmt, size
//   ("20 MiB", "≥ 1024 MiB" or ""); text "Image too large". It holds no
//   image: picking it copies nothing.
// - "link": the text is one URL (http, https, file) or mailto: address.
// - "colour": one colour, #rgb, #rrggbb, #rrggbbaa, rgb()/rgba() or oklch().
//   swatch: Qt's "#aarrggbb".
// - "text": everything else.
// A text or link entry may also name files: path (the first, `~` kept as
// copied) and more (how many follow). Its text is one path starting with
// `/` or `~/`, or file:// URLs only (a file manager's text/uri-list, which
// cliphist lists on one line). Whether the path exists is not known here:
// kindOf() makes it "file" once the service found it (Clipboard.files). One
// file:// URL is therefore a "file" when it exists, else a "link".
// A preview cliphist cut short (it ends in "…") is always "text".

// The text clipboard.sh stores in place of an image over its cap, followed by
// the image's type and size ("\u0001myelin:too-large image/png 20971520")
const PLACEHOLDER = "\u0001myelin:too-large ";

// cliphist's preview of an image: [[ binary data 12 KiB png 800x600 ]]
const imagePreview = /^\[\[ binary data ([0-9]+ (?:B|KiB|MiB)) ([a-z]+) ([0-9]+)x([0-9]+) \]\]$/;
const url = /^(?:(?:https?|file):\/\/\S+|mailto:\S+)$/i;
const fileUrl = /^file:\/\/(?:localhost)?(\/\S*)$/i;
const number = /^[+-]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(%?)$/;

// The list output (one "<id>\t<preview>" line per entry, newest first) as
// entries; an entry of `old` with the same key and preview is kept as it
// was, so the panel keeps its row
function parse(text, db, old) {
    const known = {};
    for (const e of old)
        known[e.key] = e;
    const out = [];
    for (const line of String(text).split("\n")) {
        const tab = line.indexOf("\t");
        const id = line.substring(0, tab);
        if (tab <= 0 || !/^[0-9]+$/.test(id))
            continue;
        const preview = line.substring(tab + 1);
        const key = db + "-" + id;
        out.push(known[key] && known[key].preview === preview ? known[key] : entry(key, id, db, preview));
    }
    return out;
}

function entry(key, id, db, preview) {
    const e = {
        key: key,
        id: id,
        db: db,
        preview: preview,
        text: preview,
        kind: "text",
        fmt: "",
        w: 0,
        h: 0,
        size: "",
        swatch: "",
        path: "",
        more: 0
    };
    const m = imagePreview.exec(preview);
    if (m) {
        e.kind = "image";
        e.fmt = m[2];
        e.w = Number(m[3]);
        e.h = Number(m[4]);
        e.size = m[1];
        e.text = `${m[2]} ${m[3]} × ${m[4]} · ${m[1]}`;
    } else if (preview.startsWith(PLACEHOLDER)) {
        const about = preview.substring(PLACEHOLDER.length).split(" ");
        e.kind = "large";
        e.fmt = about[0].replace(/^image\//, "");
        const n = /^([0-9]+)(\+?)$/.exec(about[1] ?? "");
        e.size = n ? (n[2] !== "" ? "≥ " : "") + sizeText(Number(n[1])) : "";
        e.text = "Image too large";
    } else if (!preview.endsWith("…")) {
        const swatch = colour(preview);
        if (swatch !== "") {
            e.kind = "colour";
            e.swatch = swatch;
        } else if (url.test(preview)) {
            e.kind = "link";
        }
        const paths = filePaths(preview);
        if (paths.length > 0) {
            e.path = paths[0];
            e.more = paths.length - 1;
        }
    }
    e.map = Match.foldMap(e.text);
    return e;
}

// A byte count as cliphist writes an image's size: B, KiB or MiB, no decimals
function sizeText(bytes) {
    const units = ["B", "KiB", "MiB"];
    let n = bytes;
    let i = 0;
    while (n >= 1024 && i < units.length - 1) {
        n /= 1024;
        i++;
    }
    return `${Math.round(n)} ${units[i]}`;
}

// The kind the panel shows: a text or link entry naming a file that exists
// (`files`: { <key>: true }, from Clipboard.files) is a "file"
function kindOf(e, files) {
    return e.path !== "" && files[e.key] === true ? "file" : e.kind;
}

// The file paths a text names: itself when it is one path (`/…` or `~/…`),
// the paths of its file:// URLs when it is nothing else, else none
function filePaths(text) {
    if (text.startsWith("/") || text.startsWith("~/"))
        return [text];
    const out = [];
    for (const word of text.split(" ")) {
        const m = fileUrl.exec(word);
        if (!m)
            return [];
        try {
            out.push(decodeURIComponent(m[1]));
        } catch (e) {
            return [];
        }
    }
    return out;
}

// One colour as Qt's "#aarrggbb", else ""
function colour(text) {
    const s = text.trim().toLowerCase();
    let m = /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/.exec(s);
    if (m) {
        let h = m[1];
        if (h.length === 3)
            h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
        // CSS puts the alpha last, Qt first
        return h.length === 8 ? "#" + h.substring(6) + h.substring(0, 6) : "#ff" + h;
    }
    m = /^rgba?\((.*)\)$/.exec(s);
    if (m) {
        const v = args(m[1]);
        if (v === null || v.length < 3 || v.length > 4)
            return "";
        const rgb = v.slice(0, 3).map(x => x.percent ? x.value / 100 : x.value / 255);
        return hex(rgb, v.length === 4 ? alpha(v[3]) : 1);
    }
    m = /^oklch\((.*)\)$/.exec(s);
    if (m) {
        const v = args(m[1].replace(/deg(?=\s|\/|$)/, ""));
        if (v === null || v.length < 3 || v.length > 4)
            return "";
        // CSS: L 100% is 1, C 100% is 0.4, h in degrees
        if (v[2].percent)
            return "";
        const L = v[0].percent ? v[0].value / 100 : v[0].value;
        const C = v[1].percent ? v[1].value / 100 * 0.4 : v[1].value;
        const h = v[2].value * Math.PI / 180;
        return hex(Oklab.toSrgb(L, C * Math.cos(h), C * Math.sin(h)), v.length === 4 ? alpha(v[3]) : 1);
    }
    return "";
}

// A colour function's arguments, comma ("1, 2, 3, 0.5") or space syntax
// ("1 2 3 / 0.5"), as [{ value, percent }]; null when one isn't a number
function args(inner) {
    let parts;
    if (inner.includes(",")) {
        parts = inner.split(",").map(p => p.trim());
    } else {
        const slash = inner.split("/");
        if (slash.length > 2)
            return null;
        parts = slash[0].trim().split(/\s+/);
        if (slash.length === 2)
            parts.push(slash[1].trim());
    }
    const out = [];
    for (const p of parts) {
        const m = number.exec(p);
        if (!m)
            return null;
        out.push({
            value: parseFloat(p),
            percent: m[1] === "%"
        });
    }
    return out;
}

function alpha(x) {
    return x.percent ? x.value / 100 : x.value;
}

// sRGB channels and an alpha (0..1, clamped) as "#aarrggbb"
function hex(rgb, a) {
    const byte = v => {
        const n = Math.round(Math.min(1, Math.max(0, v)) * 255);
        return (n < 16 ? "0" : "") + n.toString(16);
    };
    return "#" + byte(a) + rgb.map(byte).join("");
}

// The folded words of a query
function words(query) {
    return Match.fold(query).split(/\s+/).filter(w => w !== "");
}

// Entries of both lists matching every word of `query` (any case, accents
// ignored), pinned first. A history text entry that is also pinned (same
// preview, not cut short) shows only once.
function search(entries, pinned, query) {
    const w = words(query);
    const match = e => w.every(x => e.map.text.includes(x));
    const pinnedTexts = new Set(pinned.filter(p => p.kind !== "image" && !p.preview.endsWith("…")).map(p => p.preview));
    return pinned.filter(match).concat(entries.filter(e => match(e) && !(e.kind !== "image" && pinnedTexts.has(e.preview))));
}

// The letters of an entry's text to light for `query`: [start, end) ranges
// of the text, each word's first match
function ranges(e, query) {
    return Match.wordRanges(e.map, words(query));
}
