.pragma library

// Rules Audio, the sound view and the gallery's Audio share. An output is
// a PipeWire sink: Audio's nodes, or the gallery's Audio's plain objects of
// the same shape (name, description, nickname, properties). Its properties
// are there only while the node is bound (Audio binds the default one
// always, the others while the sound view is open).

// The highest volume set from the shell, as a level: sound.max (100 to 150
// percent) from `settings` (Settings); above 1 boosts
function highest(settings) {
    return settings.valueAt("sound.max") / 100;
}

// A slider's or a volume key's step, as a level: sound.step percent
function step(settings) {
    return settings.valueAt("sound.step") / 100;
}

// The microphone shows on the sound panel: sound.mic, while an app records
// (`recording`)
function micShown(settings, recording) {
    return settings.valueAt("sound.mic") === true && recording;
}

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
