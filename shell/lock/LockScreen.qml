pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The session lock (ext-session-lock): one surface per monitor while
// Lock.wanted, each a LockContent; the face (clock, field or ring) only on
// `mainOutput` (the island's monitor; "" = the first screen). Not part of the
// island. shell.qml creates it once, as its first child.
//
// Reality vs wish: the session lock follows `wish.locked`, the Lock service's
// wish, and every change of the real lock is reported back (Lock.report).
// Quickshell 0.3.2 doesn't signal the end of a lock through `locked`, only
// through secureStateChanged, emitted while the lock object still exists, so
// the report reads the state a moment later.
//
// Hot reload: the new WlSessionLock takes over the old one's lock and keeps it
// only if its own `locked` is already true when it reloads; with false it
// unlocks. So the wish lives here in a PersistentProperties declared before
// the WlSessionLock (children reload in order, matched by position: keep this
// file the first child of shell.qml and the order below). The Lock singleton
// is reloaded after the root tree, too late to hold it.
Scope {
    id: root

    property string mainOutput: ""
    // Read at start (the passwd file), so no lock frame waits for the name
    readonly property string userName: Account.name

    // The wish, kept across a reload
    PersistentProperties {
        id: wish

        reloadableId: "lockWish"

        property bool locked: false
    }

    WlSessionLock {
        id: session

        locked: wish.locked
        onLockStateChanged: Qt.callLater(root.report)
        onSecureStateChanged: Qt.callLater(root.report)

        // Nothing in here may fail to load: a surface that can't be created
        // ends the lock ("Aborting lock")
        WlSessionLockSurface {
            id: surface

            // The window's own colour shows before the first frame
            color: Theme.ground

            LockContent {
                anchors.fill: parent
                // qmllint disable missing-property
                output: surface.screen ? surface.screen.name : ""
                // qmllint enable missing-property
                main: root.mainOutput !== "" ? output === root.mainOutput : output === (Quickshell.screens[0]?.name ?? "")
            }
        }
    }

    // Reloaded after the session lock (its sibling above): only now does
    // `session` show the lock it took over
    PersistentProperties {
        reloadableId: "lockReport"

        onLoaded: {
            if (wish.locked)
                Lock.adopt();
            root.report();
        }
    }

    function report(): void {
        Lock.report(session.locked, session.secure);
    }

    // Taking or dropping the lock happens within the assignment, so the
    // report right after it is the real outcome (an acquire failure sends
    // no signal at all)
    Connections {
        target: Lock

        function onWantedChanged(): void {
            wish.locked = Lock.wanted;
            root.report();
        }
    }
}
