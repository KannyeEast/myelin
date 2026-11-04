pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    property bool wifiEnabled: true
    readonly property string wifiNetwork: "Home"
    property bool bluetoothEnabled: false
    readonly property string bluetoothDevice: ""

    function setWifi(enabled: bool): void {
        wifiEnabled = enabled;
    }

    function setBluetooth(enabled: bool): void {
        bluetoothEnabled = enabled;
    }
}
