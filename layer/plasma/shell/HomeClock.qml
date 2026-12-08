pragma ComponentBehavior: Bound
// Sasy home screen clock, as on Sasy OS: big thin time (Google Sans Flex 120, weight 250) in soft blue,
// date in Space Grotesk under it, top right. On the "bottom" layer: every window covers it. Updates each minute.
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-home"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.right: true
            implicitWidth: 420
            implicitHeight: 220
            margins.top: 60
            margins.right: 70
            mask: Region {}            // never takes clicks

            Column {
                anchors.right: parent.right
                spacing: 4
                Text {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(clock.date, "hh:mm")
                    color: Theme.clock
                    font.family: Theme.font
                    font.pixelSize: 120
                    font.weight: 250
                    style: Text.Raised; styleColor: "#4d000000"
                }
                Text {
                    anchors.right: parent.right
                    topPadding: -20
                    text: Qt.formatDateTime(clock.date, "ddd, dd/MM")
                    color: Theme.clock
                    font.family: Theme.fontExpressive
                    font.pixelSize: 20
                    font.weight: 350
                }
            }
        }
    }
}
