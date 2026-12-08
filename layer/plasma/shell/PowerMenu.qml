pragma ComponentBehavior: Bound
// Sasy power menu: Lock, Log out, Restart, Shut down. No Sleep: sleep does not wake on this laptop.
// Opens from the control centre's power button and from Alt+F4 when no window is open.
// Keys: Left / Right to move, Enter to choose, Esc or a click outside to close. Built only while open.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: pm
    property bool open: false

    IpcHandler { target: "power"; function toggle(): void { pm.open = !pm.open } }
    Connections { target: Bridge; function onKey(name) { if (name === "power") pm.open = !pm.open; else if (name === "dismiss") pm.open = false } }

    readonly property var actions: [
        { icon: "lock", label: "Lock", cmd: ["loginctl", "lock-session"] },
        { icon: "logout", label: "Log out", cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "logout"] },
        { icon: "restart_alt", label: "Restart", cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "logoutAndReboot"] },
        { icon: "power_settings_new", label: "Shut down", cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "logoutAndShutdown"] }
    ]
    function run(i) { open = false; Quickshell.execDetached(actions[i].cmd) }

    LazyLoader {
        active: pm.open
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-power"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            BackgroundEffect.blurRegion: Region { item: shade }

            property int current: 3                 // Shut down is chosen first, like Alt+F4 on Windows
            property real shown: 0
            Component.onCompleted: shown = 1
            Behavior on shown { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Rectangle {
                id: shade
                anchors.fill: parent
                color: Theme.scrim
                opacity: win.shown
                MouseArea { anchors.fill: parent; onClicked: pm.open = false }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: pm.open = false
                Keys.onLeftPressed: win.current = (win.current + 3) % 4
                Keys.onRightPressed: win.current = (win.current + 1) % 4
                Keys.onTabPressed: win.current = (win.current + 1) % 4
                Keys.onReturnPressed: pm.run(win.current)
                Keys.onEnterPressed: pm.run(win.current)
            }

            Column {
                anchors.centerIn: parent
                spacing: 34
                opacity: win.shown
                scale: 0.94 + 0.06 * win.shown

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "See you soon"
                    color: Theme.textLayer0
                    font.family: Theme.font; font.pixelSize: 30; font.weight: 350
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 28
                    Repeater {
                        model: pm.actions
                        Item {
                            id: btn
                            required property var modelData
                            required property int index
                            readonly property bool chosen: win.current === index
                            width: 112; height: 140
                            Rectangle {
                                id: circle
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 92; height: 92; radius: 46
                                color: btn.chosen ? Theme.primary : Theme.glassStrong
                                border.width: 1; border.color: btn.chosen ? "transparent" : Theme.glassEdge
                                Behavior on color { ColorAnimation { duration: 150 } }
                                scale: ma.pressed ? 0.9 : btn.chosen ? 1.06 : 1
                                Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.003 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: btn.modelData.icon
                                    font.family: Theme.icons; font.pixelSize: 38
                                    color: btn.chosen ? Theme.textOnPrimary : Theme.textLayer0
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 108
                                text: btn.modelData.label
                                color: btn.chosen ? Theme.textLayer0 : Theme.textLayer1
                                font.family: Theme.font; font.pixelSize: 15
                                font.weight: btn.chosen ? Font.DemiBold : Font.Normal
                            }
                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: win.current = btn.index
                                onClicked: pm.run(btn.index)
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "← → to choose  ·  Enter  ·  Esc to cancel"
                    color: Theme.subtext
                    font.family: Theme.font; font.pixelSize: 13
                }
            }
        }
    }
}
