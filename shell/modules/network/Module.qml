// Network: wired state, Wi-Fi (NetworkManager) and Bluetooth (BlueZ, while
// bluetooth.enable) as a panel with a dock icon, and the shell as BlueZ's
// pairing agent: a pairing request peeks with its answers, or opens the panel
// on its Bluetooth part.
import QtQuick

import qs.registry

ModuleSpec {
    name: "network"
    prefixes: ["network", "bluetooth"]
    deps: ["networkmanager"]
    settings: [
        Key {
            key: "bluetooth.enable"
            value: true
            label: "Bluetooth"
            doc: "BlueZ: the Bluetooth part of the Network panel and the pairing prompts and peeks. Needs "
                + "`network.enable` (the panel and the pairing peek are the network module's). `false` "
                + "leaves Bluetooth to another tool, the pairing agent too."
        },
        Key {
            key: "bluetooth.agent"
            value: true
            label: "Pairing agent"
            doc: "the shell is BlueZ's pairing agent (codes, devices pairing from their side, service "
                + "requests). `false` for a system that runs its own agent (e.g. blueman); without any "
                + "agent only devices that need no code pair. Also off while `bluetooth.enable` or the network "
                + "module is off (the prompts live in the network view and the pairing peek). See "
                + "Bluetooth pairing."
        }
    ]
    panels: [
        PanelSpec {
            name: "network"
            title: "Network"
            icon: "wifi"
            group: "connect"
            order: 10
            view: Qt.resolvedUrl("NetworkView.qml")
        }
    ]
    peeks: [
        // A Bluetooth pairing request that can be answered with a click,
        // until it is answered; over any notification and in Do not disturb;
        // over a fullscreen window like a critical notification (it waits
        // under peek.fullscreen "none")
        PeekSpec {
            kind: "pairing"
            shape: "wide"
            rank: "prompt"
            opens: "network"
            fullscreen: "critical"
            content: Qt.resolvedUrl("PairingPeek.qml")
        }
    ]
}
