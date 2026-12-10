pragma ComponentBehavior: Bound
// Sasy Launchpad for Plasma: all apps in one scrolling grid, type to search, Enter opens the first match.
// Open: Super+Space, the Sasy button in the bar, or the dock's grid button.
// Built once on first open and then only hidden, so it opens at once (icons stay loaded); one short
// fade + zoom for the whole view (no per-tile animations: those made opening stutter).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: lp
    property bool open: false
    property bool built: false                  // the window is built (hidden) soon after start, so even the first open is instant
    Timer { interval: 4000; running: true; onTriggered: lp.built = true }
    onOpenChanged: {
        if (open) built = true
        else Theme.appDragging = false          // a drag that never finished must not leave it faded
    }

    function pin(id) {
        if (!id) return
        Quickshell.execDetached(["sh", "-c",
            'f="$HOME/.config/sasy/dock.json"; [ -f "$f" ] || echo "{}" > "$f"; t="$(mktemp)"; '
            + 'jq --arg a "$1" \'.pinnedApps = ((.pinnedApps // []) | if index([$a]) then . else . + [$a] end)\' "$f" > "$t" '
            + '&& cat "$t" > "$f"; rm -f "$t"', "sh", id])
    }

    Connections { target: Bridge; function onKey(name) { if (name === "launchpad") lp.open = !lp.open; else if (name === "dismiss") lp.open = false } }

    IpcHandler {
        target: "launchpad"
        function toggle(): void { lp.open = !lp.open }
    }

    LazyLoader {
        active: lp.built
        PanelWindow {
            id: win
            // 0 = closed, 1 = open; the window stays mapped until the closing fade ends
            property real t: 0
            visible: lp.open || t > 0
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-launchpad"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: lp.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }
            // while an app is dragged, the Launchpad fades and lets the pointer reach the dock below
            Region { id: noInput }
            mask: Theme.appDragging ? noInput : null

            NumberAnimation on t { id: openAnim; running: false; to: 1; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation on t { id: closeAnim; running: false; to: 0; duration: 130; easing.type: Easing.InCubic }
            function reveal() {
                search.text = ""
                scroller.contentY = 0
                closeAnim.stop(); openAnim.start()
                search.forceActiveFocus()
            }
            Connections { target: lp; function onOpenChanged() { if (lp.open) win.reveal(); else { openAnim.stop(); closeAnim.start() } } }
            Component.onCompleted: if (lp.open) reveal()

            readonly property var apps: DesktopEntries.applications.values
                .filter(a => !a.noDisplay)
                .sort((x, y) => x.name.localeCompare(y.name))
            readonly property var shown: {
                const q = search.text.trim().toLowerCase()
                if (!q) return apps
                return apps.filter(a => (a.name + " " + (a.genericName ?? "") + " " + (a.keywords ?? []).join(" "))
                    .toLowerCase().includes(q))
            }
            onShownChanged: scroller.contentY = 0
            readonly property int cols: 7
            function launch(a) { Bridge.launch(a); lp.open = false }

            Rectangle {
                id: shade
                anchors.fill: parent
                color: Theme.scrim
                opacity: Theme.appDragging ? 0.15 : win.t
                MouseArea { anchors.fill: parent; onClicked: lp.open = false }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 70; anchors.bottomMargin: 40
                spacing: 24
                opacity: Theme.appDragging ? 0.12 : win.t
                scale: 0.96 + 0.04 * win.t

                // search pill
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 360; implicitHeight: 44; radius: 22
                    color: Theme.layer1; border.width: 1; border.color: Theme.layer0Border
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                        Text { text: "search"; font.family: Theme.icons; font.pixelSize: 20; color: Theme.subtext }
                        TextInput {
                            id: search
                            Layout.fillWidth: true
                            focus: true
                            color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: Theme.fsNormal
                            selectionColor: Theme.secondaryContainer
                            Text { visible: !search.text; text: "Search apps"; color: Theme.subtext
                                   font: search.font; anchors.verticalCenter: parent.verticalCenter }
                            Keys.onEscapePressed: lp.open = false
                            Keys.onReturnPressed: if (win.shown.length) win.launch(win.shown[0])
                            Keys.onDownPressed: scroller.flick(0, -1600)
                            Keys.onUpPressed: scroller.flick(0, 1600)
                        }
                    }
                }

                // all apps, one scrolling grid (touchpad two-finger scroll, mouse wheel, Up/Down keys)
                Flickable {
                    id: scroller
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    contentWidth: width; contentHeight: Math.max(height, grid.height + 20)
                    boundsBehavior: Flickable.StopAtBounds
                    // empty space between and around the tiles closes, like the shade
                    MouseArea { width: scroller.contentWidth; height: scroller.contentHeight; onClicked: lp.open = false }
                    Grid {
                        id: grid
                        x: (scroller.width - width) / 2; y: 4
                        columns: win.cols
                        rowSpacing: 18; columnSpacing: 26
                        Repeater {
                            model: win.shown
                            Item {
                                id: tile
                                required property var modelData
                                width: 132; height: 126
                                Rectangle { anchors.fill: parent; radius: Theme.radiusNormal
                                            color: tm.containsMouse ? Theme.layer1Hover : "transparent" }
                                IconImage {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 10
                                    implicitSize: 72
                                    asynchronous: true
                                    source: Quickshell.iconPath(tile.modelData.icon, "application-x-executable")
                                    scale: tm.pressed ? 0.9 : (tm.containsMouse ? 1.08 : 1)
                                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.002 } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 92
                                    width: parent.width - 8; horizontalAlignment: Text.AlignHCenter
                                    text: tile.modelData.name; elide: Text.ElideRight
                                    color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: Theme.fsSmall
                                }
                                // click: open. Right-click: pin to the dock. Drag: drop it on the dock to pin it there.
                                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            preventStealing: true        // a drag on a tile pins it; it does not scroll the grid
                                            drag.target: dragProxy
                                            onPressed: dragProxy.Drag.imageSource = Quickshell.iconPath(tile.modelData.icon, "application-x-executable")
                                            onClicked: e => e.button === Qt.RightButton ? lp.pin(tile.modelData.id) : win.launch(tile.modelData) }
                                Item {
                                    id: dragProxy
                                    width: 1; height: 1
                                    Drag.active: tm.drag.active
                                    Drag.dragType: Drag.Automatic
                                    Drag.supportedActions: Qt.CopyAction
                                    Drag.hotSpot: Qt.point(24, 24)
                                    Drag.mimeData: ({ "text/uri-list": "file:///usr/share/applications/" + tile.modelData.id + ".desktop\r\n" })
                                    Drag.onDragStarted: Theme.appDragging = true
                                    Drag.onDragFinished: action => {
                                        Theme.appDragging = false
                                        dragProxy.x = 0; dragProxy.y = 0
                                        if (action === Qt.CopyAction) lp.open = false
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
