// A singleton Qt can't build: the settings check copies only the modules'
// manifests, so it never compiles this one (it would fail the check if it
// did: Qt compiles every singleton of a folder it imports).
pragma Singleton

import Quickshell

Singleton {
    property NoSuchType broken
}
