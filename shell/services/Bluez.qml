pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// BlueZ through Quickshell.Bluetooth: adapter on/off, devices, connect,
// disconnect, search, pair. Quickshell has no pairing agent, so only devices
// that pair without a PIN or passkey (Just Works) pair from here, unless
// another agent runs on the system. Named Bluez because Bluetooth is
// Quickshell's singleton.
Singleton {
    id: root

    // Quickshell 0.3.2's Bluetooth type info leaves the adapter's type
    // unresolvable and declares its models opaque, so the linter can't see
    // these two; they work at runtime.
    // qmllint disable unresolved-type missing-property
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var allDevices: Bluetooth.devices.values
    // qmllint enable unresolved-type missing-property
    readonly property bool available: adapter !== null
    readonly property bool blocked: adapter ? adapter.state === BluetoothAdapterState.Blocked : false
    readonly property bool enabled: adapter ? adapter.enabled : false
    readonly property bool searching: adapter ? adapter.discovering : false
    // Connected, then paired, then the rest, each by name. Discovered devices
    // without a name of their own (name falls back to the address) left out.
    readonly property var devices: allDevices.filter(d => d.paired || d.deviceName !== "").sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    readonly property string connectedNames: devices.filter(d => d.connected).map(d => d.name).join(", ")

    // Just paired here: trust and connect once pairing is through
    property BluetoothDevice pairingDevice: null
    // Paired while already connected (only the link, no profiles): connect
    // again after it drops
    property BluetoothDevice reconnectDevice: null

    function setEnabled(on: bool): void {
        if (!adapter || on && blocked)
            return;
        if (!on)
            stopSearch();
        adapter.enabled = on;
    }

    function search(): void {
        if (!adapter || !adapter.enabled)
            return;
        if (!adapter.discovering)
            adapter.discovering = true;
        searchTimer.restart();
    }

    function stopSearch(): void {
        searchTimer.stop();
        if (adapter && adapter.discovering)
            adapter.discovering = false;
    }

    function stateText(d: var): string {
        if (d.pairing)
            return "Pairing…";
        if (d.state === BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (d.state === BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        if (d.connected)
            return "Connected";
        return d.paired ? "Paired" : "Not paired";
    }

    // Connecting a connected or connecting device (and the like) only logs an
    // error in Quickshell, hence the state checks
    function connectDevice(d: var): void {
        if (!d.connected && d.state !== BluetoothDeviceState.Connecting)
            d.connect();
    }

    function toggle(d: var): void {
        if (d.connected) {
            if (d.state !== BluetoothDeviceState.Disconnecting)
                d.disconnect();
        } else if (d.paired) {
            connectDevice(d);
        } else if (!d.pairing) {
            pairingDevice = d;
            d.pair();
        }
    }

    Connections {
        target: root.pairingDevice

        function onPairedChanged(): void {
            const d = root.pairingDevice;
            if (!d.paired)
                return;
            root.pairingDevice = null;
            d.trusted = true;
            if (!d.connected) {
                root.connectDevice(d);
            } else {
                root.reconnectDevice = d;
                reconnectTimer.restart();
            }
        }
    }

    Connections {
        target: root.reconnectDevice

        function onConnectedChanged(): void {
            const d = root.reconnectDevice;
            if (d.connected)
                return;
            reconnectTimer.stop();
            root.reconnectDevice = null;
            root.connectDevice(d);
        }
    }

    // The link may stay up with its profiles after all: stop waiting
    Timer {
        id: reconnectTimer

        interval: 5000
        onTriggered: root.reconnectDevice = null
    }

    Timer {
        id: searchTimer

        interval: 30000
        onTriggered: root.stopSearch()
    }
}
