.pragma library

// The kinds of Bluetooth pairing request (Bluez.requestKind), by how they
// are answered.

// A code to type here: they open the network view (typing needs the
// keyboard); every other kind (a code to confirm, a device pairing from its
// side, a service, a code shown) is answered on the peek
var entry = ["passkey", "pin"];
// A code shown to type on the device: nothing to answer but Cancel
var display = ["displayPasskey", "displayPin"];
