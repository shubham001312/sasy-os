pragma ComponentBehavior: Bound
// Sasy dark / light switch, animated: a circle in the new mode's colour grows from the top right until it covers
// the screen, the sun turns into the moon (or back) in the middle, the real switch happens behind it
// (sasy-theme), then it fades away. So you never see apps flash from one mode to the other.
// Start it with Events.themeToggle() or `qs -c sasy-shell ipc call theme toggle`. Clicks pass through.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: ts
    property bool active: false
    property bool toDark: true
    Connections { target: Events; function onThemeToggle() { ts.start() } }
    IpcHandler { target: "theme"; function toggle(): void { ts.start() } }

    function start() {
        if (active) return
        toDark = !Theme.dark
        active = true
    }
    Process {
        id: apply
        command: [Quickshell.env("HOME") + "/.local/bin/sasy-theme", ts.toDark ? "dark" : "light"]
    }

    LazyLoader {
        active: ts.active
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-theme-switch"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }
            mask: Region {}                                  // never takes clicks

            readonly property color paper: ts.toDark ? "#13151e" : "#f8f5fc"
            readonly property color ink: ts.toDark ? "#b8c3ff" : "#3d50c8"
            readonly property real reach: Math.hypot(width, height) * 2 + 40
            property real grow: 0                            // 0..1 circle size
            property real fade: 1                            // whole overlay
            property real turn: 0                            // 0..1 icon change

            SequentialAnimation {
                running: true
                ParallelAnimation {
                    NumberAnimation { target: win; property: "grow"; to: 1; duration: 460; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: win; property: "turn"; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
                ScriptAction { script: apply.running = true }           // the real switch, hidden behind the circle
                PauseAnimation { duration: 750 }                        // apps repaint in the new colours
                NumberAnimation { target: win; property: "fade"; to: 0; duration: 420; easing.type: Easing.OutCubic }
                ScriptAction { script: ts.active = false }
            }

            Item {
                anchors.fill: parent
                opacity: win.fade
                Rectangle {                                    // the growing circle, centred near the control centre
                    width: win.reach * win.grow; height: width; radius: width / 2
                    x: parent.width - 120 - width / 2; y: 60 - height / 2
                    color: win.paper
                }
                Item {                                         // sun <-> moon
                    anchors.centerIn: parent
                    width: 160; height: 160
                    opacity: Math.min(1, win.grow * 2)
                    Text {
                        anchors.centerIn: parent
                        text: ts.toDark ? "light_mode" : "dark_mode"          // the mode you are leaving
                        font.family: Theme.icons; font.pixelSize: 120; color: win.ink
                        opacity: 1 - win.turn; rotation: 90 * win.turn; scale: 1 - 0.5 * win.turn
                    }
                    Text {
                        anchors.centerIn: parent
                        text: ts.toDark ? "dark_mode" : "light_mode"          // the mode you are entering
                        font.family: Theme.icons; font.pixelSize: 120; color: win.ink
                        opacity: win.turn; rotation: -90 * (1 - win.turn); scale: 0.5 + 0.5 * win.turn
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 + 100
                    text: ts.toDark ? "Dark mode" : "Light mode"
                    color: win.ink; opacity: win.turn
                    font.family: Theme.font; font.pixelSize: 22; font.weight: 400
                }
            }
        }
    }
}
