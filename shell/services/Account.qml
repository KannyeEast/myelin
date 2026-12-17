pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The user the lock screen shows: the login name ($USER), the full name (the
// first field of /etc/passwd's GECOS for that login, else the login), its
// initial, and the picture: AccountsService's for the login, else ~/.face,
// the first that can be read ("" for none). Read once at start, so no lock
// frame waits for it; a missing file is no error.
Singleton {
    id: root

    readonly property string login: Quickshell.env("USER") ?? ""
    readonly property string name: fullName !== "" ? fullName : login
    // The first character (a whole code point), upper case
    readonly property string initial: (Array.from(name)[0] ?? "").toUpperCase()
    readonly property string picture: accountsService.found ? accountsService.path : face.found ? face.path : ""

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

    component Candidate: FileView {
        property bool found: false

        printErrors: false
        onLoaded: found = true
        onLoadFailed: found = false
    }

    Candidate {
        id: accountsService

        path: root.login !== "" ? "/var/lib/AccountsService/icons/" + root.login : ""
    }

    Candidate {
        id: face

        path: (Quickshell.env("HOME") ?? "") !== "" ? Quickshell.env("HOME") + "/.face" : ""
    }
}
