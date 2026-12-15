.pragma library

// An output (a PipeWire sink: Audio's nodes, or the gallery's Audio's plain
// objects of the same shape: name, description, nickname, properties) for
// Audio and the sound view alike. Its properties are there only while the
// node is bound (Audio binds the default one always, the others while the
// sound view is open).

// Its name for a list
function name(node) {
    return node.description || node.nickname || node.name;
}

// What it is, for its icon: "headphones" (headphones or a headset, by its
// form factor or its icon name), "display" (a TV, or HDMI or DisplayPort:
// a monitor's speakers), else "speaker"
function kind(node) {
    const p = node.properties ?? {};
    const form = p["device.form-factor"] ?? "";
    const icon = p["device.icon-name"] ?? p["device.icon_name"] ?? "";
    if (["headphone", "headset", "hands-free", "handset"].includes(form) || /headphone|headset/.test(icon))
        return "headphones";
    if (form === "tv" || /hdmi|displayport/i.test(`${node.name} ${p["device.profile.name"] ?? ""}`))
        return "display";
    return "speaker";
}
