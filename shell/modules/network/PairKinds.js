.pragma library

// The kinds of Bluetooth pairing request (Bluez.requestKind), by how they
// are answered, and what the peek and the network view's prompt show of a
// request (its code, its service).

// A code to type here: they open the network view (typing needs the
// keyboard); every other kind (a code to confirm, a device pairing from its
// side, a service, a code shown) is answered on the peek
var entry = ["passkey", "pin"];
// A code shown to type on the device: nothing to answer but Cancel
var display = ["displayPasskey", "displayPin"];

// A pairing code as styled text, a passkey (6 digits) spaced in threes
// ("482 913"); the first `lit` digits (typed on the device) in `litColor`.
// `escaped` is Markup.escaped (a library script can't reach qs.lib).
function code(text, lit, litColor, escaped) {
    const chars = Array.from(text).map(c => escaped(c));
    const spaced = part => part.map((c, i) => (i > 0 && i % 3 === 0 && chars.length === 6 ? " " : "") + c).join("");
    const all = spaced(chars);
    if (lit <= 0)
        return all;
    const cut = spaced(chars.slice(0, lit)).length;
    return `<font color="${litColor}">${all.slice(0, cut)}</font>${all.slice(cut)}`;
}

// The common profiles a device asks for (a service request), by their
// 16-bit id in the Bluetooth base UUID (BlueZ lib/bluetooth/uuid.h)
var services = {
    "110a": "Audio",
    "110b": "Audio",
    "110d": "Audio",
    "110c": "Media controls",
    "110e": "Media controls",
    "1108": "Calls",
    "1112": "Calls",
    "111e": "Calls",
    "111f": "Calls",
    "1124": "Input",
    "1812": "Input",
    "1115": "Network",
    "1116": "Network",
    "1117": "Network",
    "112e": "Contacts",
    "112f": "Contacts",
    "1130": "Contacts",
    "1132": "Messages",
    "1133": "Messages",
    "1134": "Messages",
    "1105": "File transfer",
    "1106": "File transfer"
};

// A service's name from its UUID; "" for one not in the list
function serviceName(uuid) {
    const m = /^0000([0-9a-f]{4})-0000-1000-8000-00805f9b34fb$/i.exec(uuid);
    return m ? services[m[1].toLowerCase()] ?? "" : "";
}
