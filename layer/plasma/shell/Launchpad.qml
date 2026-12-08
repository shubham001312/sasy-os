pragma ComponentBehavior: Bound
// Sasy Launchpad for Plasma: all apps in pages, type to search, Enter opens the first match.
// Built only while open. Open: Super+Space, the Sasy button in the bar, or the dock's grid button.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: lp
    property bool open: false
    onOpenChanged: if (!open) Theme.appDragging = false      // a drag that never finished must not leave it faded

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
        active: lp.open
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-launchpad"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            // while an app is dragged, the Launchpad fades and lets the pointer reach the dock below
            Region { id: noInput }
            mask: Theme.appDragging ? noInput : null

            readonly property var apps: DesktopEntries.applications.values
                .filter(a => !a.noDisplay)
                .sort((x, y) => x.name.localeCompare(y.name))
            readonly property var shown: {
                const q = search.text.trim().toLowerCase()
                if (!q) return apps
                return apps.filter(a => (a.name + " " + (a.genericName ?? "") + " " + (a.keywords ?? []).join(" "))
                    .toLowerCase().includes(q))
            }
            readonly property int cols: 7
            readonly property int rows: 4
            readonly property int perPage: cols * rows
            readonly property int pages: Math.max(1, Math.ceil(shown.length / perPage))
            property int page: 0
            onShownChanged: page = 0
            function launch(a) { Bridge.launch(a); lp.open = false }

            Rectangle {
                id: shade
                anchors.fill: parent
                color: Theme.scrim
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 180 } }
                MouseArea { anchors.fill: parent; onClicked: lp.open = false
                            onWheel: w => win.page = Math.max(0, Math.min(win.pages - 1, win.page + (w.angleDelta.y < 0 ? 1 : -1))) }
            }

            ColumnLayout {
                anchors.fill: parent
                opacity: Theme.appDragging ? 0.12 : 1
                Behavior on opacity { NumberAnimation { duration: 160 } }
                anchors.topMargin: 70; anchors.bottomMargin: 50
                spacing: 24
                scale: shade.opacity < 1 ? 0.96 : 1
                Behavior on scale { SpringAnimation { spring: 4; damping: 0.35; epsilon: 0.002 } }

                // (the shade fades too)
                Binding { target: shade; property: "opacity"; value: 0.15; when: Theme.appDragging }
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
                            Keys.onRightPressed: e => { if (!search.text) win.page = Math.min(win.pages - 1, win.page + 1); else e.accepted = false }
                            Keys.onLeftPressed: e => { if (!search.text) win.page = Math.max(0, win.page - 1); else e.accepted = false }
                        }
                    }
                }

                // app grid, one page at a time
                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Grid {
                        id: grid
                        anchors.centerIn: parent
                        columns: win.cols
                        rowSpacing: 18; columnSpacing: 26
                        Repeater {
                            model: win.shown.slice(win.page * win.perPage, (win.page + 1) * win.perPage)
                            Item {
                                id: tile
                                required property var modelData
                                required property int index
                                width: 132; height: 126
                                opacity: 0
                                Component.onCompleted: appear.start()
                                NumberAnimation on opacity { id: appear; running: false; to: 1; duration: 220 }
                                Rectangle { anchors.fill: parent; radius: Theme.radiusNormal
                                            color: tm.containsMouse ? Theme.layer1Hover : "transparent" }
                                IconImage {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 10
                                    implicitSize: 72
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

                // page dots (the current one stretches)
                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    visible: win.pages > 1
                    Repeater {
                        model: win.pages
                        Rectangle {
                            required property int index
                            width: index === win.page ? 22 : 8; height: 8; radius: 4
                            color: index === win.page ? Theme.primary : Theme.outlineVariant
                            Behavior on width { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.3 } }
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: win.page = parent.index }
                        }
                    }
                }
            }
        }
    }
}
