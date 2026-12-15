.pragma library

// A display (Brightness: { label, output }) and its output, for Brightness
// and the display view alike (the gallery's Brightness too: plain objects of
// the same shape).

// The display is on `output` (a known one)
function onOutput(d, output) {
    return output !== "" && d.output === output;
}

// The display on `output` in `list`, else the first; null for an empty list
function onOutputOrFirst(list, output) {
    return list.find(d => onOutput(d, output)) ?? list[0] ?? null;
}

// Its label, and its output between `before` and `after` when that is known
// and not the label itself ("Built-in · eDP-1", "Built-in (eDP-1)")
function nameOf(d, before, after) {
    return d.output !== "" && d.output !== d.label ? d.label + before + d.output + after : d.label;
}
