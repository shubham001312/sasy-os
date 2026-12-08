pragma ComponentBehavior: Bound
// Sasy screenshot: drag over an area (click = whole screen, Esc = cancel). The picture is saved in
// ~/Pictures/Screenshots, copied to the clipboard, and the Dynamic Island shows it.
// Keys: Print or Super+Shift+S. IPC: screenshot region|full.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: ss
    property bool picking: false
    // bar, dock and island hide from the moment the picker opens until the picture is taken
    onPickingChanged: if (picking) Theme.capturing = true

    function capture(x, y, w, h) {
        Theme.capturing = true
        picking = false
        delay.area = [x, y, w, h].map(v => String(Math.round(v)))
        delay.restart()                // let the picker vanish before KWin takes the picture
    }
    Timer { id: delay; interval: 250; property var area: []
            onTriggered: { shot.command = ["python3", "-I", Quickshell.shellDir + "/island/shot.py"].concat(area); shot.running = true } }
    Process {
        id: shot
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Events.screenshot(p) } }
        onExited: Theme.capturing = false
    }

    Connections { target: Bridge; function onKey(name) {
            if (name === "dismiss") { if (ss.picking) { ss.picking = false; Theme.capturing = false } }
            else if (name === "screenshot") ss.picking = true
            else if (name === "fullshot") { const s = Quickshell.screens[0]; ss.capture(0, 0, s.width, s.height) }
        } }

    IpcHandler {
        target: "screenshot"
        function region(): void { ss.picking = true }
        function full(): void { const s = Quickshell.screens[0]; ss.capture(0, 0, s.width, s.height) }
        function area(x: int, y: int, w: int, h: int): void { ss.capture(x, y, w, h) }
    }

    LazyLoader {
        active: ss.picking
        PanelWindow {
            id: pick
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }

            property real x0: 0; property real y0: 0; property real x1: 0; property real y1: 0
            property bool dragging: false
            readonly property real sx: Math.min(x0, x1); readonly property real sy: Math.min(y0, y1)
            readonly property real sw: Math.abs(x1 - x0); readonly property real sh: Math.abs(y1 - y0)
            readonly property color shade: "#66000000"

            // dim everything outside the selection
            Rectangle { x: 0; y: 0; width: parent.width; height: pick.dragging ? pick.sy : parent.height; color: pick.shade }
            Rectangle { visible: pick.dragging; x: 0; y: pick.sy + pick.sh; width: parent.width; height: parent.height - y; color: pick.shade }
            Rectangle { visible: pick.dragging; x: 0; y: pick.sy; width: pick.sx; height: pick.sh; color: pick.shade }
            Rectangle { visible: pick.dragging; x: pick.sx + pick.sw; y: pick.sy; width: parent.width - x; height: pick.sh; color: pick.shade }
            Rectangle { visible: pick.dragging; x: pick.sx; y: pick.sy; width: pick.sw; height: pick.sh
                        color: "transparent"; border.width: 2; border.color: Theme.primary; radius: 4 }
            Rectangle {   // size label
                visible: pick.dragging && pick.sw > 30
                x: pick.sx; y: Math.max(4, pick.sy - 30); radius: 8; color: Theme.layer0
                width: sizeText.implicitWidth + 16; height: 24
                Text { id: sizeText; anchors.centerIn: parent; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 12
                       text: Math.round(pick.sw * 1.25) + " × " + Math.round(pick.sh * 1.25) }
            }
            Rectangle {   // hint
                visible: !pick.dragging
                anchors.horizontalCenter: parent.horizontalCenter; y: 70
                radius: 20; color: Theme.layer0; border.width: 1; border.color: Theme.layer0Border
                width: hint.implicitWidth + 32; height: 40
                Text { id: hint; anchors.centerIn: parent; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 14
                       text: "Drag to capture  ·  Click for the whole screen  ·  Esc to cancel" }
            }

            Item { anchors.fill: parent; focus: true; Keys.onEscapePressed: { ss.picking = false; Theme.capturing = false } }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: e => { if (e.button === Qt.RightButton) { ss.picking = false; Theme.capturing = false; return }
                                  pick.x0 = pick.x1 = e.x; pick.y0 = pick.y1 = e.y; pick.dragging = true }
                onPositionChanged: e => { pick.x1 = e.x; pick.y1 = e.y }
                onReleased: e => {
                    if (e.button === Qt.RightButton) return
                    if (pick.sw > 4 && pick.sh > 4) ss.capture(pick.sx, pick.sy, pick.sw, pick.sh)
                    else ss.capture(0, 0, pick.width, pick.height)
                }
            }
        }
    }
}
