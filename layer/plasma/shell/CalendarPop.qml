pragma ComponentBehavior: Bound
// Sasy calendar: click the clock in the bar. Month view (weeks start on Monday), today highlighted, arrows or the
// mouse wheel change the month, "Today" jumps back. Esc or a click outside closes. Built only while open.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: cal
    property bool open: false
    property real anchorX: 0                  // centre of the clock in the bar
    Connections { target: Bridge; function onKey(name) { if (name === "dismiss") cal.open = false } }
    IpcHandler { target: "calendar"; function toggle(): void { cal.open = !cal.open } }

    LazyLoader {
        active: cal.open
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-calendar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            anchors { top: true; bottom: true; left: true; right: true }
            BackgroundEffect.blurRegion: Region { item: card; radius: card.radius }

            SystemClock { id: clock; precision: SystemClock.Minutes }
            readonly property date today: clock.date
            property int year: today.getFullYear()
            property int month: today.getMonth()
            function step(by) {
                const d = new Date(year, month + by, 1); year = d.getFullYear(); month = d.getMonth()
            }
            // 42 days: from the Monday on or before the 1st
            readonly property var days: {
                const first = new Date(year, month, 1)
                const lead = (first.getDay() + 6) % 7
                const out = []
                for (let i = 0; i < 42; i++) out.push(new Date(year, month, 1 - lead + i))
                return out
            }
            function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
            function weekOf(d) {              // ISO week number
                const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
                const day = t.getUTCDay() || 7; t.setUTCDate(t.getUTCDate() + 4 - day)
                return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7)
            }

            property real shown: 0
            Component.onCompleted: shown = 1
            Behavior on shown { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.003 } }

            MouseArea { anchors.fill: parent; onClicked: cal.open = false }
            Item { anchors.fill: parent; focus: true
                   Keys.onEscapePressed: cal.open = false
                   Keys.onLeftPressed: win.step(-1)
                   Keys.onRightPressed: win.step(1) }

            RectangularShadow { anchors.fill: card; radius: card.radius; blur: 24; offset.y: 6; color: "#55000000"; opacity: card.opacity }
            Rectangle {
                id: card
                width: 340; height: col.implicitHeight + 36
                x: Math.max(10, Math.min(parent.width - width - 10, cal.anchorX - width / 2))
                y: Theme.barHeight + 2 * Theme.barInset + 8 - (1 - win.shown) * 14
                opacity: Math.min(1, win.shown * 1.4)
                radius: 22
                color: Theme.glassStrong
                border.width: 1; border.color: Theme.glassEdge
                MouseArea { anchors.fill: parent
                            onWheel: w => win.step(w.angleDelta.y > 0 ? -1 : 1) }

                ColumnLayout {
                    id: col
                    x: 18; y: 18; width: parent.width - 36
                    spacing: 12
                    // today, big
                    ColumnLayout {
                        spacing: -2
                        Text { text: Qt.formatDate(win.today, "dddd"); color: Theme.primary
                               font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { text: Qt.formatDate(win.today, "d MMMM yyyy"); color: Theme.textLayer0
                               font.family: Theme.font; font.pixelSize: 24; font.weight: 400 }
                        Text { text: "Week " + win.weekOf(win.today); color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.glassEdge }
                    // month and arrows
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: Qt.formatDate(new Date(win.year, win.month, 1), "MMMM yyyy")
                               color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Rectangle {
                            visible: win.year !== win.today.getFullYear() || win.month !== win.today.getMonth()
                            implicitWidth: todayText.implicitWidth + 20; implicitHeight: 28; radius: 14
                            color: todayMa.containsMouse ? Theme.layer1Hover : Theme.layer1
                            Text { id: todayText; anchors.centerIn: parent; text: "Today"; color: Theme.primary
                                   font.family: Theme.font; font.pixelSize: 12 }
                            MouseArea { id: todayMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { win.year = win.today.getFullYear(); win.month = win.today.getMonth() } }
                        }
                        Repeater {
                            model: [["chevron_left", -1], ["chevron_right", 1]]
                            Rectangle {
                                id: arrow
                                required property var modelData
                                implicitWidth: 28; implicitHeight: 28; radius: 14
                                color: arrowMa.containsMouse ? Theme.layer1Hover : "transparent"
                                Text { anchors.centerIn: parent; text: arrow.modelData[0]; font.family: Theme.icons
                                       font.pixelSize: 20; color: Theme.textLayer0 }
                                MouseArea { id: arrowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: win.step(arrow.modelData[1]) }
                            }
                        }
                    }
                    // weekday names
                    Row {
                        Layout.fillWidth: true
                        Repeater {
                            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                            Text { required property string modelData; required property int index
                                   width: col.width / 7; horizontalAlignment: Text.AlignHCenter
                                   text: modelData; color: index >= 5 ? Theme.primary : Theme.subtext
                                   font.family: Theme.font; font.pixelSize: 12 }
                        }
                    }
                    // days
                    Grid {
                        Layout.fillWidth: true
                        columns: 7
                        Repeater {
                            model: win.days
                            Item {
                                id: cell
                                required property var modelData
                                readonly property bool inMonth: modelData.getMonth() === win.month
                                readonly property bool isToday: win.sameDay(modelData, win.today)
                                width: col.width / 7; height: 38
                                Rectangle {
                                    anchors.centerIn: parent; width: 32; height: 32; radius: 16
                                    color: cell.isToday ? Theme.primary : (cellMa.containsMouse ? Theme.layer1Hover : "transparent")
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: cell.modelData.getDate()
                                    color: cell.isToday ? Theme.textOnPrimary : cell.inMonth ? Theme.textLayer0 : Theme.inactive
                                    font.family: Theme.font; font.pixelSize: 13
                                    font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                                }
                                MouseArea { id: cellMa; anchors.fill: parent; hoverEnabled: true }
                            }
                        }
                    }
                }
            }
        }
    }
}
