.pragma library

// The launcher's matching (Apps): folding, how well a query matches an app's
// search texts (its tier), the matched letters to light, and the name of the
// program an entry runs; the clipboard's search (Clip.js) folds and lights
// with it too. Pure functions over plain values.
//
// Texts are folded to lowercase without accents ("É" -> "e") one character at
// a time, and every folded character remembers the characters of the original
// it came from, so a match in the folded text maps back to the original even
// where folding changes the length (decomposed accents, Hangul syllables).

// The tiers, best first; 0 is no match
const EXACT = 1;    // the name is the query
const PREFIX = 2;   // the name starts with the query
const WORD = 3;     // a word in the name starts with it
const FUZZY = 4;    // the query's letters in order in the name ("ffx")
const GENERIC = 5;  // the generic name ("browser")
const KEYWORDS = 6; // a keyword (matches, never shown)
const OTHER = 7;    // desktop id, comment (3+ letters), a category's start (3+ letters)
const EXEC = 8;     // the program the entry runs
const TYPO = 9;     // the start of a word of the name with a small typo

// Combining accents, dropped after NFD
const marks = /[\u0300-\u036f]/g;
const separator = /[\s\-_.\/]/;

function foldChar(ch) {
    return ch.normalize("NFD").replace(marks, "").toLowerCase();
}

// { text, from, to }: the folded text, and for each of its characters the
// range [from, to) of the original it came from. A character folding to
// nothing (a separate accent) joins the range of the one before it, so a
// lit "é" keeps its accent.
function foldMap(s) {
    const src = String(s ?? "");
    let text = "";
    const from = [];
    const to = [];
    let at = 0;
    for (const ch of src) {
        const piece = foldChar(ch);
        if (piece === "" && to.length > 0)
            to[to.length - 1] = at + ch.length;
        for (let i = 0; i < piece.length; i++) {
            from.push(at);
            to.push(at + ch.length);
        }
        text += piece;
        at += ch.length;
    }
    return {
        text: text,
        from: from,
        to: to
    };
}

// Lowercase without accents ("É" -> "e")
function fold(s) {
    return foldMap(s).text;
}

// The search texts of an app (Apps keeps them on each item): folded, the
// name's and generic name's maps back to the original for lit letters
function keys(name, generic, keywords, id, comment, categories, command) {
    const n = foldMap(name);
    const g = foldMap(generic);
    return {
        name: n.text,
        generic: g.text,
        keywords: keywords.map(k => fold(k)),
        id: fold(id),
        comment: fold(comment),
        categories: categories.map(c => fold(c)),
        exec: execName(command),
        maps: {
            name: n,
            generic: g
        }
    };
}

// The folded file name of the program a desktop entry's command runs: past
// `VAR=value` settings, `env` (with its options and settings) and
// `flatpak run` (with its options); "" when there is none
function execName(command) {
    const args = Array.from(command ?? []).map(a => String(a));
    let i = 0;
    const base = a => a.substring(a.lastIndexOf("/") + 1);
    for (;;) {
        if (i >= args.length)
            return "";
        const a = args[i];
        if (/^[A-Za-z_][A-Za-z0-9_]*=/.test(a)) {
            i++;
        } else if (base(a) === "env") {
            i++;
            while (i < args.length && args[i].startsWith("-")) {
                // These take the next argument
                i += ["-u", "--unset", "-C", "--chdir", "-S", "--split-string"].includes(args[i]) ? 2 : 1;
            }
        } else if (base(a) === "flatpak" && args[i + 1] === "run") {
            i += 2;
            while (i < args.length && args[i].startsWith("-"))
                i++;
        } else {
            return fold(base(a));
        }
    }
}

// 4: equal, 3: starts with q, 2: a word starts with q, 1: q inside, 0: none
function textTier(text, q) {
    if (text === "")
        return 0;
    if (text === q)
        return 4;
    if (text.startsWith(q))
        return 3;
    return wordStart(text, q) >= 0 ? 2 : text.indexOf(q) >= 0 ? 1 : 0;
}

// Where a word of text starts with q (past the first), else -1
function wordStart(text, q) {
    for (let i = text.indexOf(q, 1); i >= 0; i = text.indexOf(q, i + 1)) {
        if (separator.test(text[i - 1]))
            return i;
    }
    return -1;
}

// Where q sits in text: at its start (0), at a word's start, else anywhere
// inside; -1 when it isn't there
function run(text, q) {
    if (text.startsWith(q))
        return 0;
    const word = wordStart(text, q);
    return word >= 0 ? word : text.indexOf(q);
}

// The positions of q's letters (spaces left out) in text, in order and as
// early as they come; null when they are not all there
function letters(text, q) {
    const out = [];
    let from = 0;
    for (const ch of q.replace(/\s+/g, "")) {
        const i = text.indexOf(ch, from);
        if (i < 0)
            return null;
        out.push(i);
        from = i + 1;
    }
    return out.length > 0 ? out : null;
}

// The best tier of the search texts `k` for the folded query `q`, 0 when
// nothing matches
function tier(k, q) {
    if (k.name === q)
        return EXACT;
    if (k.name.startsWith(q))
        return PREFIX;
    if (wordStart(k.name, q) >= 0)
        return WORD;
    if (letters(k.name, q) !== null)
        return FUZZY;
    if (textTier(k.generic, q) > 0)
        return GENERIC;
    if (k.keywords.some(kw => textTier(kw, q) > 0))
        return KEYWORDS;
    if (textTier(k.id, q) > 0 || q.length >= 3 && (textTier(k.comment, q) > 0 || k.categories.some(c => textTier(c, q) >= 3)))
        return OTHER;
    if (textTier(k.exec, q) > 0)
        return EXEC;
    if (typo(k.name, q) > 0)
        return TYPO;
    return 0;
}

// The letters to light for the folded query `q`: { name, generic }, each a
// list of [start, end) ranges in the original text. The name's when it
// matches (the run at its start or a word's start, else the run inside it,
// else each letter in order), else the generic name's run; keywords and the
// other texts never show.
function ranges(k, q) {
    const none = {
        name: [],
        generic: []
    };
    if (q === "")
        return none;
    const at = run(k.name, q);
    if (at >= 0)
        return {
            name: original(k.maps.name, [[at, at + q.length]]),
            generic: []
        };
    const each = letters(k.name, q);
    if (each !== null)
        return {
            name: original(k.maps.name, each.map(i => [i, i + 1])),
            generic: []
        };
    const inGeneric = run(k.generic, q);
    if (inGeneric >= 0)
        return {
            name: [],
            generic: original(k.maps.generic, [[inGeneric, inGeneric + q.length]])
        };
    return none;
}

// The letters to light for folded words that must each be in a text (the
// clipboard's search): each word's first occurrence in the folded text of
// `map` (a foldMap), as [start, end) ranges of the original text; a word not
// in it lights nothing
function wordRanges(map, words) {
    const folded = [];
    for (const w of words) {
        const at = map.text.indexOf(w);
        if (w !== "" && at >= 0)
            folded.push([at, at + w.length]);
    }
    return original(map, folded);
}

// Folded ranges as ranges of the original text, in order, touching and
// overlapping ones joined
function original(map, folded) {
    const out = [];
    for (const r of folded.slice().sort((a, b) => a[0] - b[0])) {
        const start = map.from[r[0]];
        const end = map.to[r[1] - 1];
        const last = out[out.length - 1];
        if (last && start <= last[1])
            last[1] = Math.max(last[1], end);
        else
            out.push([start, end]);
    }
    return out;
}

// The fewest edits (a letter added, dropped, changed or two swapped)
// between q and the start of a word of text, when it is a small typo
// (1 edit, 2 from 8 letters on; q of at least 4 letters); else 0
function typo(text, q) {
    if (q.length < 4)
        return 0;
    const limit = q.length >= 8 ? 2 : 1;
    let best = limit + 1;
    const words = text.split(separator).concat([text]);
    for (const w of words) {
        for (let len = q.length - 1; len <= q.length + 1; len++) {
            if (len < 1 || len > w.length)
                continue;
            best = Math.min(best, distance(q, w.substring(0, len)));
        }
    }
    return best <= limit ? best : 0;
}

// Optimal string alignment distance (Damerau-Levenshtein without
// repeated edits of one place)
function distance(a, b) {
    const d = [];
    for (let i = 0; i <= a.length; i++) {
        d.push([i]);
        for (let j = 1; j <= b.length; j++)
            d[i].push(i === 0 ? j : 0);
    }
    for (let i = 1; i <= a.length; i++) {
        for (let j = 1; j <= b.length; j++) {
            const cost = a[i - 1] === b[j - 1] ? 0 : 1;
            let v = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost);
            if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1])
                v = Math.min(v, d[i - 2][j - 2] + 1);
            d[i][j] = v;
        }
    }
    return d[a.length][b.length];
}
