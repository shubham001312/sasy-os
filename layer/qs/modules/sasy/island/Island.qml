pragma ComponentBehavior: Bound
// Sasy Dynamic Island: a black pill under the bar, at the top centre.
// Hidden when nothing is happening. Shows the playing song (small), grows on hover into a player,
// and pops open for a few seconds when a notification arrives.
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

Scope {
    id: root
    readonly property MprisPlayer player: MprisController.activePlayer
    readonly property bool hasMusic: player !== null && (player.trackTitle ?? "").length > 0
    property bool hovered: false
    property var notif: null      // the notification shown right now, or null

    // what the island shows: "hidden" | "music" | "player" | "notif"
    readonly property string mode: notif !== null ? "notif"
        : hasMusic ? (hovered ? "player" : "music")
        : "hidden"

    Connections {
        target: Notifications
        function onNotify(n) {
            if (Notifications.silent) return
            root.notif = { app: n.appName, summary: n.summary, body: n.body, icon: n.appIcon, image: n.image }
            notifTimer.restart()
        }
    }
    Timer { id: notifTimer; interval: 3500; onTriggered: root.notif = null }
    Timer { id: leaveTimer; interval: 350; onTriggered: root.hovered = false }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:sasyIsland"
            WlrLayershell.layer: WlrLayer.Overlay
            anchors.top: true
            margins.top: Appearance.sizes.barHeight + 6
            implicitWidth: 460
            implicitHeight: 170
            mask: Region { item: pill }

            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                color: "#000000"
                border.width: 1
                border.color: "#1affffff"
                antialiasing: true
                readonly property var size: ({
                    hidden: [120, 0], music: [230, 36], player: [440, 156], notif: [380, 64]
                })[root.mode]
                width: size[0]
                height: size[1]
                radius: Math.min(height / 2, 30)
                opacity: root.mode === "hidden" ? 0 : 1
                clip: true
                // Apple-like springy morph between shapes
                Behavior on width { SpringAnimation { spring: 3.2; damping: 0.28; epsilon: 0.3 } }
                Behavior on height { SpringAnimation { spring: 3.2; damping: 0.3; epsilon: 0.3 } }
                Behavior on opacity { NumberAnimation { duration: 180 } }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) { leaveTimer.stop(); root.hovered = true }
                        else leaveTimer.restart()
                    }
                }

                // ---- small: art + title + moving bars
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6; anchors.rightMargin: 14
                    spacing: 10
                    opacity: root.mode === "music" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Art { size: 26 }
                    StyledText {
                        Layout.fillWidth: true
                        text: root.player?.trackTitle ?? ""
                        color: "white"; elide: Text.ElideRight
                        font.pixelSize: 13
                    }
                    Bars { playing: root.player?.isPlaying ?? false }
                }

                // ---- big: player
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10
                    opacity: root.mode === "player" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    RowLayout {
                        spacing: 14
                        Art { size: 72; corner: 16 }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            StyledText {
                                Layout.fillWidth: true
                                text: root.player?.trackTitle ?? ""
                                color: "white"; elide: Text.ElideRight
                                font.pixelSize: 16; font.weight: Font.DemiBold
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: root.player?.trackArtist ?? ""
                                color: "#99ffffff"; elide: Text.ElideRight
                                font.pixelSize: 13
                            }
                        }
                        Bars { playing: root.player?.isPlaying ?? false }
                    }
                    // progress
                    Rectangle {
                        Layout.fillWidth: true
                        height: 4; radius: 2; color: "#33ffffff"
                        Rectangle {
                            height: parent.height; radius: 2; color: "white"
                            width: parent.width * Math.max(0, Math.min(1,
                                (root.player?.length ?? 0) > 0 ? root.player.position / root.player.length : 0))
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 28
                        Btn { icon: "skip_previous"; onClicked: root.player?.previous() }
                        Btn { icon: (root.player?.isPlaying ?? false) ? "pause" : "play_arrow"; big: true
                              onClicked: root.player?.togglePlaying() }
                        Btn { icon: "skip_next"; onClicked: root.player?.next() }
                    }
                    Timer { // keep the progress moving while open
                        running: root.mode === "player" && (root.player?.isPlaying ?? false)
                        interval: 1000; repeat: true
                        onTriggered: root.player?.positionChanged()
                    }
                }

                // ---- notification
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 18
                    spacing: 12
                    opacity: root.mode === "notif" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    MaterialSymbol { text: "notifications"; iconSize: 24; color: "white" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            text: root.notif?.summary || root.notif?.app || ""
                            color: "white"; elide: Text.ElideRight
                            font.pixelSize: 14; font.weight: Font.DemiBold
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: root.notif?.body ?? ""
                            textFormat: Text.PlainText
                            color: "#99ffffff"; elide: Text.ElideRight
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }

    // album art, rounded
    component Art: Rectangle {
        property int size: 26
        property int corner: size / 2
        implicitWidth: size; implicitHeight: size
        radius: corner; color: "#222"; clip: true
        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 160; sourceSize.height: 160
        }
    }
    // three small bars that dance while music plays
    component Bars: Row {
        property bool playing: false
        spacing: 3
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: 3; radius: 1.5; color: "white"
                anchors.verticalCenter: parent.verticalCenter
                height: 6
                SequentialAnimation on height {
                    running: parent.playing
                    loops: Animation.Infinite
                    NumberAnimation { to: 6 + (index % 2 ? 10 : 14); duration: 260 + index * 70; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 5; duration: 240 + index * 60; easing.type: Easing.InOutSine }
                }
            }
        }
    }
    component Btn: MouseArea {
        property string icon: ""
        property bool big: false
        implicitWidth: big ? 40 : 30; implicitHeight: implicitWidth
        cursorShape: Qt.PointingHandCursor
        MaterialSymbol { anchors.centerIn: parent; text: parent.icon; iconSize: parent.big ? 34 : 26; color: "white"; fill: 1 }
    }
}
