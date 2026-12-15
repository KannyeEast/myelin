import QtQuick
import Quickshell.Services.Notifications

// One notification as the shell keeps it: in the history, in the peek queue,
// on the peek. Made by Notifications, for a notification that arrives or one
// restored from the history file.
//
// While the app's notification lives, `notif` links to it: its changes (an
// app replacing it in place) are copied in, and its actions work. A restored
// entry has no link and no actions. The link turns null before the object
// goes away (Notifications.removeEntry), and Quickshell deletes the object
// after its closed() handlers, so everything here copes with a null `notif`.
QtObject {
    id: root

    // Own id, `<arrival ms>-<counter>`; the D-Bus id restarts at 1 with every
    // run, so it can't key the history
    property string entryId
    property Notification notif: null

    property string appName
    // A themed icon name, or "" (an app icon that is a file is the image)
    property string appIcon
    property string desktopEntry
    property string summary
    property string body
    // NotificationUrgency: 0 low, 1 normal, 2 critical
    property int urgency: 1
    // Arrival in ms; an update that changes the text moves it to now, unless
    // it carries a progress value
    property real time: 0
    // A copy of the image in the image cache, "" until saved (or never)
    property string imageFile
    // What to show while the notification lives: an image URL (qsimage for
    // image-data, file:// for a path), "" if none
    property string liveImage
    // 0-100 from the "value" hint, -1 without one
    property int progress: -1
    // ms from the app: -1 = the server's choice, 0 = never expires
    property int expireTimeout: -1
    property bool resident: false
    // x-canonical-private-synchronous or x-dunst-stack-tag, "" if none
    property string stackTag
    // Seen in the notifications view (the unread count leaves it out)
    property bool seen: false
    // Kept in the history (and its file); a transient one only peeks
    property bool inHistory: true
    // ms its peek had left when another peek or an opened state pushed it
    // aside; its next peek shows that long. -1: none. Not saved.
    property int remaining: -1

    // Mute and group key: the desktop entry, else the app name
    readonly property string appKey: desktopEntry !== "" ? desktopEntry : appName
    readonly property bool critical: urgency === NotificationUrgency.Critical
    readonly property bool live: notif !== null
    readonly property var actions: notif ? notif.actions : []
    // What a view shows: the saved copy, else the live image
    readonly property string image: imageFile !== "" ? "file://" + imageFile : liveImage

    // The app changed the notification in place (replaces_id). Several
    // properties change one after the other; this comes once after all of
    // them, with what changed: { text, image, other, hints } (booleans).
    signal updated(var changes)
    // The notification closed (the app withdrew it, an action ran, or the
    // shell dismissed it); `notif` is about to go away
    signal closed(int reason)

    property var pending: null

    function note(what: string): void {
        if (pending === null) {
            pending = {};
            Qt.callLater(flush);
        }
        pending[what] = true;
    }

    function flush(): void {
        const changes = pending ?? {};
        pending = null;
        updated(changes);
    }

    property Connections watch: Connections {
        target: root.notif

        function onSummaryChanged(): void {
            root.note("text");
        }
        function onBodyChanged(): void {
            root.note("text");
        }
        function onAppNameChanged(): void {
            root.note("text");
        }
        function onAppIconChanged(): void {
            root.note("image");
        }
        function onImageChanged(): void {
            root.note("image");
        }
        function onUrgencyChanged(): void {
            root.note("text");
        }
        function onExpireTimeoutChanged(): void {
            root.note("other");
        }
        function onResidentChanged(): void {
            root.note("other");
        }
        function onHintsChanged(): void {
            root.note("hints");
        }
        function onClosed(reason: int): void {
            root.closed(reason);
        }
    }
}
