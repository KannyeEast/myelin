pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The user the lock screen shows: the login name ($USER), the full name (the
// first field of /etc/passwd's GECOS for that login, else the login), its
// initial, and the pictures to try in order (AccountsService's, then
// ~/.face). Read once at start, so no lock frame waits for it.
Singleton {
    id: root

    readonly property string login: Quickshell.env("USER") ?? ""
    readonly property string name: fullName !== "" ? fullName : login
    // The first character (a whole code point), upper case
    readonly property string initial: (Array.from(name)[0] ?? "").toUpperCase()
    readonly property var pictures: login === "" ? [] : ["/var/lib/AccountsService/icons/" + login, (Quickshell.env("HOME") ?? "") + "/.face"]

    property string fullName: ""

    function parse(text: string): void {
        for (const line of text.split("\n")) {
            const fields = line.split(":");
            if (fields.length >= 5 && fields[0] === login) {
                fullName = fields[4].split(",")[0].trim();
                return;
            }
        }
    }

    FileView {
        path: root.login !== "" ? "/etc/passwd" : ""
        printErrors: false
        onLoaded: root.parse(text())
    }
}
