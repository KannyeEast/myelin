.pragma library

// The join form's rules on the values typed, shared by Network.qml and its
// gallery fixture: a WPA key's length, the fields a join still needs, the
// inner authentication per EAP method.

// Inner authentication (phase 2) per EAP method, as NetworkManager names
// them: PEAP carries EAP methods, TTLS the plain ones
var phase2Methods = {
    peap: ["mschapv2", "gtc"],
    ttls: ["pap", "mschapv2", "mschap", "chap"]
};

// A text's length in UTF-8 bytes (an SSID and a WPA key are counted in bytes)
function byteLength(text) {
    return encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, "x").length;
}

// What is wrong with a WPA key typed so far; "" when it would do (or nothing
// is typed yet): 8 to 63 bytes, or 64 hex digits
function pskHint(key) {
    const bytes = byteLength(key);
    if (bytes === 0 || bytes >= 8 && bytes <= 63 || /^[0-9a-fA-F]{64}$/.test(key))
        return "";
    return bytes < 8 ? "At least 8 characters" : "At most 63 characters";
}

// A field a join still needs is empty (the form's Join waits for it):
// the SSID, a WPA key, for 802.1X the username, password and a picked CA file
function joinMissing(o) {
    return o.ssid === "" || o.security === "psk" && o.password === "" || o.security === "eap" && (o.identity === "" || o.password === "" || o.ca === "file" && o.caPath === "");
}
