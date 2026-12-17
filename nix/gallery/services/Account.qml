pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Account.qml: the world's user (`user`: name,
// login, picture; "@/images/..." for the generated ones).
Singleton {
    readonly property var data: Fixture.world.user ?? {}

    readonly property string login: data.login ?? ""
    readonly property string name: data.name ?? login
    readonly property string initial: (Array.from(name)[0] ?? "").toUpperCase()
    readonly property string picture: data.picture ?? ""
}
