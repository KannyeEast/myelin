import QtQuick

// The notifications' provider for Bus (Bus.notifications): an instance
// overrides post and registers itself (how: Bus).
QtObject {
    // Posts a notification from the shell itself (the fields: the
    // notifications module's Notifications.post)
    function post(d: var): void {
    }
}
