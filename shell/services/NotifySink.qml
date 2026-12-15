import QtQuick

// The notifications' provider for Bus (Bus.notifications): an instance
// overrides post and registers itself (how: Bus).
QtObject {
    // Posts a notification from the shell itself (the fields:
    // Notifications.post)
    function post(d: var): void {
    }
}
