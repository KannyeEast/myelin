import QtQuick

// The microphone's provider for Bus (Bus.mic): an instance binds `shown` and
// `apps` and registers itself (how: Bus).
QtObject {
    // An app records from the microphone and the shell shows it
    property bool shown: false
    // The names of the apps recording
    property list<string> apps: []
}
