pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "Sinks.js" as Sinks

// Sound: the default output's volume with its mute button (no title), the
// output as a chip under it (its kind's icon, its name, a Bluetooth
// output's battery) that opens the outputs inline, the one in use checked
// (a pick makes another the default and closes the list), the microphone
// while an app records (sound.mic: "in use by" the apps, the default
// input's volume with its mute button), and the apps playing audio, one
// row each (its icon, its name, its own volume; while the pointer is on the
// row the icon is the app's mute button; a muted app is dimmed). A right
// click on an app's row opens "Play on" under it: the outputs again, the
// one the app plays on checked; a pick moves the app there and closes it
// (only with pw-metadata and more than one output). Without an output the
// volume row greys out and the chip gives way to "No output". The outputs
// and the apps scroll on their own, sharing what the rest leaves of the
// panel's height; a row coming or going fades. The output sliders go up to
// sound.max (a mark at 100 % above it); the wheel and the arrow keys move
// every slider by sound.step. Keys: Up and Down move the keyboard focus
// between the sliders, Left and Right change the focused one (none
// focused: the volume), m mutes it.
PanelView {
    id: root

    // The dock's speaker: struck out while muted
    dockLive: ({
            path: Audio.muted ? Icons.volumeX : Icons.volume2
        })

    // The outputs list under the chip is open (closed whenever the view opens)
    property bool outputsOpen: false
    // The app whose Play on is open, "" for none (closed whenever the view
    // opens)
    property string playOnApp: ""
    readonly property bool showOutputs: outputsOpen && Audio.ready
    readonly property bool showApps: Audio.apps.length > 0
    readonly property var kindIcons: ({
            headphones: Icons.headphones,
            display: Icons.monitor,
            speaker: Icons.speaker
        })
    readonly property real battery: Audio.ready ? Audio.sinkBattery(Audio.sink) : -1

    // Height for the two lists: the panel's maximum less the rest (the
    // apps' label, the outputs' card around its list) and the gaps
    readonly property real listRoom: {
        const fixed = [volumeRow.implicitHeight + volumeRow.Layout.bottomMargin, chip.visible ? chip.implicitHeight : -1, micSection.visible ? micSection.implicitHeight : -1, empty.visible ? empty.implicitHeight : -1].filter(h => h >= 0);
        const items = fixed.length + (showOutputs ? 1 : 0) + (showApps ? 1 : 0);
        const used = fixed.reduce((sum, h) => sum + h, 0) + (items - 1) * spacing + (showOutputs ? 2 * Theme.gapSmall : 0) + (showApps ? appsLabel.implicitHeight : 0);
        return Theme.panelMaxHeight - 2 * padding - used;
    }
    // Both lists whole while they fit; else each at least half the room,
    // and what one doesn't need goes to the other. Whole pixels: the
    // layout rounds a fraction up, past the room.
    readonly property real outputsHeight: {
        if (!showOutputs)
            return 0;
        const want = outputsCard.contentHeight;
        const apps = showApps ? appList.contentHeight : 0;
        return Math.floor(want + apps <= listRoom ? want : Math.min(want, Math.max(listRoom / 2, listRoom - apps)));
    }
    readonly property real appsHeight: Math.floor(Math.min(appList.contentHeight, listRoom - outputsHeight))

    // The outputs' properties and the apps' streams are bound only while
    // this view is open
    Binding {
        target: Audio
        property: "viewing"
        value: root.active
    }

    // The view takes the keyboard focus, for the keys below
    onActiveChanged: {
        if (active) {
            outputsOpen = false;
            playOnApp = "";
            forceActiveFocus();
        }
    }

    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            moveFocus(event.key === Qt.Key_Down ? 1 : -1);
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            // A focused slider takes these itself: here none is, so the volume
            if (!Audio.ready || !focusAt(0))
                return;
            (volumeRow.control as Slider).stepBy(event.key === Qt.Key_Right ? 1 : -1);
        } else if (event.key === Qt.Key_M) {
            const i = RowFocus.focused(controls());
            const row = i >= 0 ? rows()[i] : Audio.ready ? volumeRow : null;
            if (!row || !row.toggles)
                return;
            row.toggled();
        } else {
            return;
        }
        event.accepted = true;
    }

    // The rows with a slider above the apps: the volume (while there is an
    // output), the microphone (while it shows)
    function fixedRows(): var {
        return (Audio.ready ? [volumeRow] : []).concat(micSection.visible ? [micRow] : []);
    }

    // The rows with a slider, top down: fixedRows, then the apps; null for
    // an app's row the list hasn't made
    function rows(): var {
        const list = fixedRows();
        for (let i = 0; i < appList.count; i++) {
            const item = appList.itemAtIndex(i);
            // An app delegate's row (itemAtIndex is typed Item)
            // qmllint disable missing-property
            list.push(item ? item.row : null);
            // qmllint enable missing-property
        }
        return list;
    }

    // Their sliders, the stops of RowFocus
    function controls(): var {
        return rows().map(r => r ? r.control : null);
    }

    // Gives row i's slider the keyboard focus, the apps' list scrolled to
    // it first (which makes its row); false when there is no such row
    function focusAt(i: int): bool {
        const appsFrom = fixedRows().length;
        if (i >= appsFrom)
            appList.positionViewAtIndex(i - appsFrom, ListView.Contain);
        const row = rows()[i] ?? null;
        if (!row)
            return false;
        row.control.forceActiveFocus();
        return true;
    }

    // The focus `delta` rows down (up); from none to the first
    function moveFocus(delta: int): void {
        const count = rows().length;
        if (count > 0)
            focusAt(RowFocus.next(RowFocus.focused(controls()), delta, count));
    }

    // A list that scrolls on its own (with the fade into `ground`, the
    // colour under it); a row coming or going fades in or out, the rows
    // after it move (Theme.rowMove). `middleIn`: whether the middle of a row
    // (its y and height) is in view; a row cut past it has no icons (the
    // software renderer draws them past the clip).
    // No key navigation of its own: Up and Down from a focused slider in it
    // must reach the view (moveFocus), not move the list's currentIndex.
    component RowList: ListView {
        id: list

        property color ground: Theme.sunken

        function middleIn(rowY: real, rowHeight: real): bool {
            const middle = rowY + rowHeight / 2;
            return middle >= contentY && middle <= contentY + height;
        }

        clip: true
        keyNavigationEnabled: false
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        spacing: Theme.rowGap

        add: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.quickDuration
            }
        }
        remove: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Theme.quickDuration
            }
        }
        displaced: Transition {
            NumberAnimation {
                property: "y"
                duration: Theme.rowMove
                easing.type: Theme.morphEasing
            }
        }

        ScrollFade {
            flick: list
            ground: list.ground
        }
    }

    // Outputs in a card (the chip's list, an app's Play on), each with its
    // kind's icon (`kindIcons`), its name and a Bluetooth output's battery,
    // `current` checked; a pick emits `picked`. Listed while `open`, under
    // `title` when there is one. The list is `listHeight` high (all of it
    // unless set) and scrolls past it. `outerShown(y, height)`: whether a
    // row at y in the card is in view of a list the card scrolls with (its
    // icons hide past that list's edge too).
    component OutputCard: Rectangle {
        id: card

        property bool open: false
        property string title: ""
        property var current: null
        property var kindIcons: ({})
        property real listHeight: cardList.contentHeight
        property var outerShown: (y, height) => true
        readonly property real contentHeight: cardList.contentHeight

        signal picked(node: var)

        function rowShown(rowY: real, rowHeight: real): bool {
            return cardList.middleIn(rowY, rowHeight) && outerShown(cardColumn.y + cardList.y + rowY - cardList.contentY, rowHeight);
        }

        implicitHeight: cardColumn.implicitHeight + 2 * Theme.gapSmall
        radius: Theme.openRowRadius
        color: Theme.openRow

        ColumnLayout {
            id: cardColumn

            x: Theme.gapSmall
            y: Theme.gapSmall
            width: parent.width - 2 * Theme.gapSmall
            spacing: Theme.gapSmall

            Label {
                Layout.leftMargin: Theme.rowPadding
                visible: card.title !== ""
                text: card.title
                textFormat: Text.PlainText
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            RowList {
                id: cardList

                Layout.fillWidth: true
                Layout.preferredHeight: card.listHeight
                ground: Qt.tint(Theme.sunken, Theme.openRow)
                model: ScriptModel {
                    values: card.open ? Audio.sinks : []
                }

                delegate: ItemRow {
                    id: output

                    required property var modelData
                    readonly property real battery: Audio.sinkBattery(modelData)

                    width: cardList.width
                    title: Sinks.name(modelData)
                    selected: modelData === card.current
                    onClicked: card.picked(modelData)

                    lead: Icon {
                        opacity: card.rowShown(output.y, output.height) ? 1 : 0
                        path: card.kindIcons[Sinks.kind(output.modelData)]
                    }

                    trailing: [
                        Label {
                            visible: output.battery >= 0
                            text: Format.percent(output.battery)
                            color: Theme.inkMuted
                            tabular: true
                            font.pixelSize: Theme.smallFontSize
                        },
                        Icon {
                            visible: output.selected
                            opacity: card.rowShown(output.y, output.height) ? 1 : 0
                            width: Theme.iconSmall
                            height: Theme.iconSmall
                            path: Icons.check
                            color: Theme.accentInk
                        }
                    ]
                }
            }
        }
    }

    LevelRow {
        id: volumeRow

        enabled: Audio.ready
        // The volume peek's icons; a click toggles mute
        icon: Audio.muted ? Icons.volumeX : Icons.volume2
        toggles: Audio.ready
        toggleName: Audio.muted ? "Unmute" : "Mute"
        value: Audio.volume
        to: Audio.max
        tick: true
        step: Audio.step
        // Grey without an output
        muted: Audio.muted || !Audio.ready
        onMoved: value => Audio.setVolume(value)
        onToggled: Audio.toggleMute()

        Binding on valueText {
            when: !Audio.ready
            value: "—"
        }
    }

    Chip {
        id: chip

        Layout.leftMargin: Theme.rowPadding
        visible: Audio.ready
        icon: Audio.ready ? root.kindIcons[Sinks.kind(Audio.sink)] : ""
        text: Audio.ready ? Sinks.name(Audio.sink) : ""
        // The open list shows it on the row
        detail: root.battery >= 0 && !root.outputsOpen ? Format.percent(root.battery) : ""
        opens: true
        active: root.outputsOpen
        onClicked: root.outputsOpen = !root.outputsOpen
    }

    // The outputs; the one in use checked
    OutputCard {
        id: outputsCard

        Layout.fillWidth: true
        visible: root.showOutputs
        open: root.showOutputs
        current: Audio.sink
        kindIcons: root.kindIcons
        listHeight: root.outputsHeight
        onPicked: node => {
            Audio.setDefaultSink(node);
            root.outputsOpen = false;
        }
    }

    // The microphone while an app records (Audio.micShown), once the
    // default input is bound
    Section {
        id: micSection

        visible: Audio.micShown && Audio.micReady
        title: "Microphone"
        trailing: Label {
            Layout.maximumWidth: micSection.width / 2
            visible: text !== ""
            text: Audio.recordingApps.length > 0 ? "in use by " + Audio.recordingApps.join(", ") : ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.inkDim
        }

        LevelRow {
            id: micRow

            icon: Audio.micMuted ? Icons.micOff : Icons.mic
            toggles: true
            toggleName: Audio.micMuted ? "Unmute" : "Mute"
            value: Audio.micVolume
            step: Audio.step
            muted: Audio.micMuted
            onMoved: value => Audio.setMicVolume(value)
            onToggled: Audio.setMicMuted(!Audio.micMuted)
        }
    }

    // The label right over its list (no panel gap between them)
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.showApps
        spacing: 0

        Section {
            id: appsLabel

            title: "Apps"
        }

        RowList {
            id: appList

            Layout.fillWidth: true
            Layout.preferredHeight: root.appsHeight
            model: ScriptModel {
                values: Audio.apps
            }

            delegate: Item {
                id: app

                required property string modelData
                required property int index
                readonly property LevelRow row: appRow
                // Its Play on is open
                readonly property bool playing: root.playOnApp === modelData && Audio.canMove

                width: appList.width
                implicitHeight: Theme.rowHeight + (playing ? Theme.gapSmall + playOn.implicitHeight : 0)
                height: implicitHeight

                // A removed row's slider had the focus: the view takes it
                // back. Its Play on closes.
                ListView.onRemove: {
                    if (appRow.control.activeFocus)
                        root.forceActiveFocus();
                    if (root.playOnApp === modelData)
                        root.playOnApp = "";
                }

                Item {
                    width: parent.width
                    height: Theme.rowHeight

                    HoverHandler {
                        id: rowHover
                    }

                    HoverFill {
                        radius: Theme.rowRadius
                        color: Theme.hover
                        shown: rowHover.hovered
                    }

                    // Opens or closes the app's Play on, scrolled into view
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        enabled: Audio.canMove
                        onTapped: {
                            root.playOnApp = app.playing ? "" : app.modelData;
                            Qt.callLater(() => appList.positionViewAtIndex(app.index, ListView.Contain));
                        }
                    }

                    LevelRow {
                        id: appRow

                        anchors.verticalCenter: parent.verticalCenter
                        x: Theme.rowPadding
                        width: parent.width - 2 * Theme.rowPadding
                        titleInline: true
                        title: app.modelData
                        picture: Audio.appIcon(app.modelData)
                        glyph: Icons.music
                        icon: muted ? Icons.volumeX : Icons.volume2
                        toggles: true
                        toggleName: muted ? "Unmute" : "Mute"
                        hovered: rowHover.hovered
                        iconsShown: appList.middleIn(app.y, Theme.rowHeight)
                        value: Audio.appVolume(app.modelData)
                        to: Audio.max
                        tick: true
                        step: Audio.step
                        muted: Audio.appMuted(app.modelData)
                        onMoved: value => Audio.setAppVolume(app.modelData, value)
                        onToggled: Audio.setAppMuted(app.modelData, !appRow.muted)
                    }
                }

                // The outputs, the one the app plays on checked
                OutputCard {
                    id: playOn

                    y: Theme.rowHeight + Theme.gapSmall
                    width: parent.width
                    visible: app.playing
                    open: app.playing
                    title: "Play on"
                    current: open ? Audio.appOutput(app.modelData) : null
                    kindIcons: root.kindIcons
                    outerShown: (y, height) => appList.middleIn(app.y + playOn.y + y, height)
                    onPicked: node => {
                        Audio.playOn(app.modelData, node);
                        root.playOnApp = "";
                    }
                }
            }
        }
    }

    EmptyState {
        id: empty

        visible: !Audio.ready
        text: "No output"
        reason: "PipeWire isn't ready, or nothing is plugged in"
    }
}
