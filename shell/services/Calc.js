.pragma library

// The launcher's built-in calculator: a small parser for arithmetic, no eval.
// Numbers (with a decimal point), + - * / ^ %, parentheses and a sign in front.
// ^ binds tighter than a sign and groups to the right (-2^2 = -4,
// 2^3^2 = 512); % is the remainder of a division (7 % 3 = 1).
//
// evaluate(text) returns { parsed, ok, value, text, error }: parsed is false
// when the text is no calculation; ok is false also for one that has no
// result (division by zero).

function evaluate(input) {
    const tokens = tokenize(String(input));
    if (tokens === null || tokens.length === 0)
        return fail(false, "not a calculation");
    const p = { tokens: tokens, pos: 0, error: "", depth: 0 };
    let value;
    try {
        value = expression(p);
    } catch (e) {
        if (e !== "syntax")
            throw e;
        return fail(false, "not a calculation");
    }
    if (p.pos !== tokens.length)
        return fail(false, "not a calculation");
    if (p.error !== "")
        return fail(true, p.error);
    if (!isFinite(value))
        return fail(true, "no finite result");
    return { parsed: true, ok: true, value: value, text: format(value), error: "" };
}

// Text that should count as a calculation outside the calculator mode: it parses
// and has an operator (a plain number is not a calculation)
function looksLikeMath(input) {
    const s = String(input);
    return /[0-9]/.test(s) && /[-+*\/^%]/.test(s.replace(/^\s*[-+]/, "")) && evaluate(s).parsed;
}

function fail(parsed, error) {
    return { parsed: parsed, ok: false, value: NaN, text: "", error: error };
}

// Exact integers as they are; anything else to 12 significant digits without
// trailing zeros, keeping the exponent for big or tiny values (2^60 must not
// read as an exact number ending in zeros)
function format(v) {
    if (Number.isSafeInteger(v))
        return String(v);
    const s = v.toPrecision(12);
    return s.includes("e") ? s.replace(/\.?0+e/, "e") : String(parseFloat(s));
}

// Nesting deeper than this is no calculation anyone types; it would run the
// JS engine out of stack instead
const maxDepth = 64;

function deeper(p) {
    if (++p.depth > maxDepth)
        throw "syntax";
}

function tokenize(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
        const c = s[i];
        if (/\s/.test(c)) {
            i++;
        } else if (/[0-9.]/.test(c)) {
            const m = /^(\d+\.?\d*|\.\d+)/.exec(s.substring(i));
            if (m === null)
                return null;
            out.push({ kind: "num", value: parseFloat(m[1]) });
            i += m[1].length;
        } else if ("+-*/^%()".includes(c)) {
            out.push({ kind: c });
            i++;
        } else {
            return null;
        }
    }
    return out;
}

function peek(p) {
    return p.pos < p.tokens.length ? p.tokens[p.pos].kind : "";
}

// expression := term (("+" | "-") term)*
function expression(p) {
    let v = term(p);
    while (peek(p) === "+" || peek(p) === "-") {
        const op = p.tokens[p.pos++].kind;
        const r = term(p);
        v = op === "+" ? v + r : v - r;
    }
    return v;
}

// term := unary (("*" | "/" | "%") unary)*
function term(p) {
    let v = unary(p);
    while (peek(p) === "*" || peek(p) === "/" || peek(p) === "%") {
        const op = p.tokens[p.pos++].kind;
        const r = unary(p);
        if ((op === "/" || op === "%") && r === 0) {
            if (p.error === "")
                p.error = "division by zero";
            v = NaN;
        } else {
            v = op === "*" ? v * r : op === "/" ? v / r : v % r;
        }
    }
    return v;
}

// unary := ("-" | "+") unary | power
function unary(p) {
    if (peek(p) === "-" || peek(p) === "+") {
        const minus = p.tokens[p.pos++].kind === "-";
        deeper(p);
        const v = unary(p);
        p.depth--;
        return minus ? -v : v;
    }
    return power(p);
}

// power := primary ("^" unary)?   (right-assoc through unary -> power)
function power(p) {
    const base = primary(p);
    if (peek(p) === "^") {
        p.pos++;
        deeper(p);
        const exponent = unary(p);
        p.depth--;
        return Math.pow(base, exponent);
    }
    return base;
}

// primary := number | "(" expression ")"
function primary(p) {
    const k = peek(p);
    if (k === "num")
        return p.tokens[p.pos++].value;
    if (k === "(") {
        p.pos++;
        deeper(p);
        const v = expression(p);
        p.depth--;
        if (peek(p) !== ")")
            throw "syntax";
        p.pos++;
        return v;
    }
    throw "syntax";
}
