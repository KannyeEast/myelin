// A library importing past Qt and Quickshell (the flake check modules-bad):
// qs.services, a quoted path, a Qt.labs module and a name that only starts
// like QtQuick are refused; the other imports pass
import QtQuick
import QtQuick.Layouts
import QtQml
import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel
import QtQuickExtras
import qs.services
import "../theme"

Item {}
