pragma ComponentBehavior: Bound
// Sasy Dynamic Island for Plasma (part of the stand-alone `qs -c sasy-shell` config, no end-4 parts).
// Sits in the middle of the top bar like a notch. Hidden when nothing happens; shows the playing song,
// opens into a player on hover or click, and pops up for: charging, screenshots (click opens them),
// copies (text, links, colours, images, files; passwords are never shown) and Bluetooth devices.
// Layer "top": fullscreen videos and games cover it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Bluetooth

Scope {
    id: root

    // ---- state
    // the player to show: the one playing, else the last one with a song
    readonly property MprisPlayer player: {
        const list = Mpris.players.values.filter(p => (p.trackTitle ?? "").length > 0)
        return list.find(p => p.isPlaying) ?? list[0] ?? null
    }
    readonly property bool hasMusic: player !== null
    property bool hovered: false
    property bool pinned: false          // clicked open; stays until clicked again or mouse leaves
    property bool pointer: false         // mouse on the pill right now
    readonly property var battery: UPower.displayDevice
    readonly property bool pluggedIn: battery.state === UPowerDeviceState.Charging
        || battery.state === UPowerDeviceState.PendingCharge || battery.state === UPowerDeviceState.FullyCharged

    // a short pop-up: "", charge, shot, clip, bt (stays while the mouse is on it)
    property string event: ""
    property var info: ({})
    function pop(kind, data, ms) { info = data; event = kind; eventTimer.interval = ms; eventTimer.restart() }
    Timer { id: eventTimer; onTriggered: root.pointer ? restart() : (root.event = "") }

    readonly property string mode: event !== "" ? event
        : hasMusic ? ((hovered || pinned) ? "player" : "music")
        : "hidden"
    onModeChanged: if (mode === "hidden") pinned = false

    onPluggedInChanged: {
        if (!pluggedIn || !battery.isLaptopBattery || !ready) return
        pop("charge", {}, 2600)
    }
    // ---- volume, microphone and brightness changes (keys, apps, other devices): a small level pop-up
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source].filter(o => o) }
    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.level("vol") }
        function onMutedChanged() { root.level("vol") }
    }
    Connections {
        target: root.source?.audio ?? null
        function onMutedChanged() { root.level("mic") }
    }
    function level(kind, value) {
        if (!ready || Theme.panelOpen) return
        if (event === "notif" || event === "shot") return          // do not push those away
        pop("osd", { kind: kind, value: value ?? 0 }, 1600)
    }
    Connections {
        target: Events
        function onLevel(kind, value) { root.level(kind, value) }
        function onInfo(icon, title, sub) {
            if (!root.ready || root.event === "notif" || root.event === "shot") return
            root.pop("info", { icon: icon, title: title, sub: sub }, 1700)
        }
    }
    // brightness keys: Plasma announces the change, then the real level is read
    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.ScreenBrightness"]
        stdout: SplitParser { onRead: line => { if (line.includes("BrightnessChanged")) briRead.running = true } }
    }
    Process {
        id: briRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(","); if (f.length >= 5) root.level("bri", Number(f[2]) / Number(f[4]))
        } }
    }

    property bool ready: false           // no "Charging" pop at start-up
    Timer { running: true; interval: 1500; onTriggered: root.ready = true }

    // screenshots taken with Sasy's screenshot tool
    property double lastShot: 0
    Connections {
        target: Events
        function onScreenshot(path) { root.lastShot = Date.now(); root.pop("shot", { path: path }, 4500) }
    }

    // copies: wl-paste runs island/clip.sh on each one (0% CPU while nothing is copied)
    Process {
        id: clipWatch
        running: true
        command: ["wl-paste", "--watch", "sh", Quickshell.shellDir + "/island/clip.sh"]
        stdout: SplitParser { onRead: line => root.copied(line) }
        onExited: clipRestart.start()
    }
    Timer { id: clipRestart; interval: 3000; onTriggered: clipWatch.running = true }
    function copied(line) {
        if (!ready || Date.now() - lastShot < 2500) return     // the screenshot pop already says "copied"
        const i = line.indexOf(" ")
        const kind = i < 0 ? line : line.slice(0, i)
        const rest = i < 0 ? "" : line.slice(i + 1).trim()
        if (kind === "text" && rest) pop("clip", { kind: "text", text: rest }, 2200)
        else if (kind === "image") pop("clip", { kind: "image", path: rest }, 2600)
        else if (kind === "files") {
            const j = rest.indexOf(" "), n = parseInt(rest), name = rest.slice(j + 1)
            pop("clip", { kind: "files", text: n > 1 ? name + " and " + (n - 1) + " more" : name }, 2200)
        }
        else if (kind === "secret") pop("clip", { kind: "secret" }, 1800)
    }

    // Bluetooth devices connecting / disconnecting
    Instantiator {
        model: Bluetooth.devices
        delegate: Connections {
            required property BluetoothDevice modelData
            target: modelData
            function onConnectedChanged() {
                if (!root.ready) return
                root.pop("bt", { name: modelData.name, on: modelData.connected,
                                 battery: modelData.batteryAvailable ? Math.round(modelData.battery * 100) : -1 }, 2600)
            }
        }
    }

    // what the pop-up shows
    readonly property var ev: {
        const d = root.info
        switch (root.event) {
        case "osd": {
            if (d.kind === "bri") return { icon: "brightness_6", bar: d.value, end: Math.round(d.value * 100) + "%", size: [280, 40] }
            if (d.kind === "mic") {
                const off = root.source?.audio?.muted ?? false
                return { icon: off ? "mic_off" : "mic", title: off ? "Microphone off" : "Microphone on", size: [230, 40] }
            }
            const a = root.sink?.audio, muted = a?.muted ?? false, v = a?.volume ?? 0
            return { icon: muted || v < 0.01 ? "volume_off" : v < 0.5 ? "volume_down" : "volume_up",
                     bar: muted ? 0 : v, end: muted ? "Muted" : Math.round(v * 100) + "%", size: [280, 40] }
        }
        case "info": return { icon: d.icon, title: d.title, sub: d.sub, size: [d.sub ? 300 : 250, d.sub ? 48 : 40] }
        case "charge": return { icon: "bolt", tint: root.green,
                                title: root.battery.state === UPowerDeviceState.Charging ? "Charging" : "Plugged in",
                                end: Math.round(root.battery.percentage * 100) + "%", size: [290, 40] }
        case "shot": return { image: d.path, title: "Screenshot", sub: "Copied  ·  click to open", size: [380, 76], open: true }
        case "bt": return { icon: d.on ? "bluetooth_connected" : "bluetooth_disabled", title: d.name,
                            sub: d.on ? "Connected" : "Disconnected", end: d.battery >= 0 ? d.battery + "%" : "", size: [310, 48] }
        case "notif": {
            const n = d.e
            const img = n?.image ?? ""
            return { image: img, appIcon: img ? "" : (n?.appIcon || n?.desktopEntry || "dialog-information"),
                     title: (n?.summary || n?.appName || "Notification"), sub: n?.body || n?.appName || "",
                     size: [420, 64], open: true, notif: true }
        }
        case "clip":
            if (d.kind === "image") return { image: d.path, title: "Image copied", size: [300, 64] }
            if (d.kind === "secret") return { icon: "key", title: "Password copied", sub: "Hidden", size: [290, 48] }
            if (d.kind === "files") return { icon: "description", title: "Copied", sub: d.text, size: [340, 48] }
            if (/^#[0-9a-fA-F]{6}$/.test(d.text)) return { swatch: d.text, title: "Colour copied", sub: d.text, size: [290, 48] }
            if (/^https?:\/\//.test(d.text)) return { icon: "link", title: "Link copied", sub: d.text, size: [360, 48] }
            return { icon: "content_copy", title: "Copied", sub: d.text, size: [360, 48] }
        }
        return { size: [290, 40] }
    }
    Timer { id: leaveTimer; interval: 300; onTriggered: { root.hovered = false; root.pinned = false } }

    // notifications (Notifs.qml receives them): critical ones stay until you act, others ~6 s (longer while hovered)
    Connections {
        target: Notifs
        function onArrived(e) {
            root.pop("notif", { e: e }, e.critical ? 60000 : 6000)
        }
    }
    // the Pause key plays / pauses the music (see kwin-bridge.js)
    Connections { target: Bridge; function onKey(name) { if (name === "playpause") root.player?.togglePlaying() } }

    // `qs -c sasy-shell ipc call island state|open|close`: for testing and for keyboard shortcuts
    IpcHandler {
        target: "island"
        function state(): string {
            return root.mode + " " + (root.player?.trackTitle ?? "-") + " " + ((root.player?.isPlaying ?? false) ? "playing" : "paused")
        }
        function open(): void { if (root.hasMusic) root.pinned = true }
        function close(): void { root.pinned = false; root.hovered = false }
        function toggle(): void { if (root.pinned) close(); else open() }
        function playPause(): void { root.player?.togglePlaying() }
    }

    // ---- look (Apple-like: true black, soft hairline, SF-like type)
    readonly property string font: Theme.font
    readonly property string icons: Theme.icons
    readonly property color dim: "#99ffffff"
    readonly property color green: "#30d158"

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-island"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            implicitWidth: 460
            implicitHeight: 250
            // only the pill takes the mouse; everything around it clicks through
            mask: Region { item: pill }

            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                // inside the bar's middle while the bar shows (the bar leaves a gap for it), at the top edge
                // while it hides. Taller pop-ups and the open player hang down from the bar.
                y: Theme.barShown ? Theme.barInset + Math.max(2, (Theme.barHeight - height) / 2) : 6
                Behavior on y { SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.3 } }
                readonly property var size: ({
                    hidden: [120, 0], music: [230, 36], player: [440, 178]
                })[root.mode] ?? root.ev.size
                width: size[0]
                height: size[1]
                // keep the bar's middle free for the small pill (pop-ups and the player just cover it for a moment)
                Binding { target: Theme; property: "islandGap"; value: root.mode === "hidden" ? 0 : 230 + 16 }
                radius: Math.min(height / 2, 30)
                color: "black"
                border.width: 1
                border.color: "#40a9b8ff"
                opacity: root.mode === "hidden" ? 0 : 1
                visible: opacity > 0
                clip: true
                antialiasing: true
                // spring morph: quick, a tiny overshoot, settles fast (no wobble)
                Behavior on width { SpringAnimation { spring: 4.2; damping: 0.36; epsilon: 0.25 } }
                Behavior on height { SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.25 } }
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                HoverHandler {
                    onHoveredChanged: {
                        root.pointer = hovered
                        if (hovered) { leaveTimer.stop(); hoverOpen.restart() }
                        else { hoverOpen.stop(); leaveTimer.restart() }
                    }
                }
                // a short wait so moving the mouse across the bar does not open it by accident
                Timer { id: hoverOpen; interval: 220; onTriggered: root.hovered = true }
                TapHandler {
                    enabled: root.mode === "music" || (root.ev.open ?? false)
                    onTapped: {
                        if (root.mode === "music") { root.pinned = true; return }
                        if (root.event === "notif") { if (!notifClose.containsMouse) Notifs.open(root.info.e); root.event = ""; return }
                        if (folderBtn.containsMouse) return
                        Qt.openUrlExternally(Bridge.fileUrl(root.info.path))
                        root.event = ""
                    }
                }

                // ---- small (as on Sasy): round cover, song title, moving bars
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6; anchors.rightMargin: 14
                    spacing: 10
                    opacity: root.mode === "music" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Art { size: 26; corner: 13 }
                    Text {
                        Layout.fillWidth: true
                        text: root.player?.trackTitle ?? ""
                        color: "white"; elide: Text.ElideRight
                        font.family: root.font; font.pixelSize: 13
                    }
                    Bars { playing: root.player?.isPlaying ?? false; active: root.mode === "music" }
                }

                // ---- big: player
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    anchors.topMargin: 16
                    spacing: 10
                    opacity: root.mode === "player" ? 1 : 0
                    scale: root.mode === "player" ? 1 : 0.92
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.4; epsilon: 0.004 } }
                    RowLayout {
                        spacing: 14
                        Art { size: 72; corner: 16 }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: root.player?.trackTitle ?? ""
                                color: "white"; elide: Text.ElideRight
                                font.family: root.font; font.pixelSize: 15; font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.player?.trackArtist || root.player?.identity || ""
                                color: root.dim; elide: Text.ElideRight
                                font.family: root.font; font.pixelSize: 13
                            }
                        }
                        Bars { playing: root.player?.isPlaying ?? false; active: root.mode === "player" }
                    }
                    // progress: click or drag to jump
                    Item {
                        id: progress
                        Layout.fillWidth: true
                        implicitHeight: 14
                        readonly property bool known: (root.player?.length ?? 0) > 0 && (root.player?.positionSupported ?? false)
                        property real frac: known ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0
                        visible: known
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: seek.pressed ? 6 : 4; radius: height / 2
                            color: "#33ffffff"
                            Behavior on height { NumberAnimation { duration: 120 } }
                            Rectangle { height: parent.height; radius: parent.radius; color: "white"; width: parent.width * progress.frac }
                        }
                        MouseArea {
                            id: seek
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.player?.canSeek ?? false
                            function jump(x) { root.player.position = Math.max(0, Math.min(1, x / width)) * root.player.length }
                            onPressed: e => jump(e.x)
                            onPositionChanged: e => { if (pressed) jump(e.x) }
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 30
                        Btn { icon: "fast_rewind"; enabled: root.player?.canGoPrevious ?? false; onClicked: root.player.previous() }
                        Btn { icon: (root.player?.isPlaying ?? false) ? "pause" : "play_arrow"; big: true
                              enabled: root.player?.canTogglePlaying ?? false; onClicked: root.player.togglePlaying() }
                        Btn { icon: "fast_forward"; enabled: root.player?.canGoNext ?? false; onClicked: root.player.next() }
                    }
                    Timer { // move the progress bar only while the player is open and playing
                        running: root.mode === "player" && (root.player?.isPlaying ?? false)
                        interval: 500; repeat: true
                        onTriggered: root.player.positionChanged()
                    }
                }

                // ---- pop-ups: picture or icon, title and detail, something on the right
                RowLayout {
                    readonly property bool on: root.event !== ""
                    anchors.fill: parent
                    anchors.leftMargin: root.ev.image ? 8 : 12; anchors.rightMargin: 16
                    spacing: 10
                    opacity: on ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    ClippingRectangle {
                        visible: !!root.ev.image
                        Layout.preferredHeight: root.event === "shot" ? 60 : 48
                        Layout.preferredWidth: root.event === "shot" ? 100 : 64
                        radius: root.event === "shot" ? 24 : 20
                        color: "#222"
                        Image { anchors.fill: parent
                                source: !root.ev.image ? "" : root.ev.image.startsWith("/") ? Bridge.fileUrl(root.ev.image) : root.ev.image
                                fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
                                sourceSize.width: 200; sourceSize.height: 120 }
                    }
                    Rectangle {
                        visible: !!root.ev.swatch
                        implicitWidth: 26; implicitHeight: 26; radius: 13
                        color: root.ev.swatch ?? "black"; border.width: 1; border.color: "#40ffffff"
                    }
                    IconImage { visible: !!root.ev.appIcon; implicitSize: 32
                                source: root.ev.appIcon ? Quickshell.iconPath(root.ev.appIcon, "dialog-information") : "" }
                    Text { visible: !!root.ev.icon; text: root.ev.icon ?? ""; font.family: root.icons; font.pixelSize: 20
                           color: root.ev.tint ?? "#b8c3ff" }
                    // level bar (volume, brightness); above 100% it shows the boost in lilac
                    Rectangle {
                        visible: root.ev.bar !== undefined
                        Layout.fillWidth: true
                        implicitHeight: 6; radius: 3; color: "#33ffffff"
                        Rectangle {
                            readonly property real v: root.ev.bar ?? 0
                            height: parent.height; radius: 3
                            width: parent.width * Math.max(0, Math.min(1, v > 1 ? v / 2 : v))
                            color: v > 1.001 ? "#d0bcff" : "white"
                            Behavior on width { NumberAnimation { duration: 90 } }
                        }
                    }
                    ColumnLayout {
                        visible: !!root.ev.title
                        Layout.fillWidth: true
                        spacing: 0
                        Text { Layout.fillWidth: true; text: root.ev.title ?? ""; color: "white"; elide: Text.ElideRight
                               font.family: root.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; visible: !!root.ev.sub; text: root.ev.sub ?? ""; color: root.dim
                               elide: Text.ElideRight; maximumLineCount: 1; font.family: root.font; font.pixelSize: 12 }
                    }
                    Text { visible: !!root.ev.end; text: root.ev.end ?? ""; color: root.ev.tint ?? "white"
                           font.family: root.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { // notifications: close without opening
                        visible: root.event === "notif"
                        text: "close"; font.family: root.icons; font.pixelSize: 18; color: root.dim
                        MouseArea { id: notifClose; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Notifs.dismiss(root.info.e); root.event = "" } }
                    }
                    Text { // screenshots: open the folder
                        visible: root.event === "shot"
                        text: "folder_open"; font.family: root.icons; font.pixelSize: 20; color: "white"
                        MouseArea { id: folderBtn; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Qt.openUrlExternally(Bridge.fileUrl(root.info.path.replace(/\/[^/]*$/, ""))); root.event = "" } }
                    }
                }
            }
        }
    }

    component Art: ClippingRectangle {
        id: art
        property int size: 18
        property int corner: Math.round(size / 3)
        implicitWidth: size; implicitHeight: size
        width: size; height: size
        radius: corner; color: "#222"; clip: true
        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 128; sourceSize.height: 128
        }
        Text { // no cover: a music note
            anchors.centerIn: parent
            visible: (root.player?.trackArtUrl ?? "") === ""
            text: "music_note"; font.family: root.icons; font.pixelSize: Math.round(art.size * 0.6); color: root.dim
        }
    }
    // four bars that bounce while music plays: about 7 steps a second, not every frame (keeps the CPU and GPU idle)
    component Bars: Row {
        id: bars
        property bool playing: false
        property bool active: true
        property int tick: 0
        spacing: 2
        height: 16
        Timer { running: bars.playing && bars.active; interval: 150; repeat: true; onTriggered: bars.tick++ }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: 3; radius: 1.5; color: "white"
                anchors.verticalCenter: parent.verticalCenter
                readonly property var steps: [[4, 9, 14, 8, 5, 11], [10, 5, 12, 15, 7, 4], [6, 13, 7, 4, 12, 9], [12, 6, 4, 10, 14, 6]][index]
                height: bars.playing && bars.active ? steps[(bars.tick + index) % steps.length] : 4
            }
        }
    }
    component Btn: MouseArea {
        id: btn
        property string icon: ""
        property bool big: false
        implicitWidth: big ? 42 : 32; implicitHeight: implicitWidth
        cursorShape: Qt.PointingHandCursor
        opacity: enabled ? 1 : 0.35
        Text {
            anchors.centerIn: parent
            text: btn.icon; font.family: root.icons; font.pixelSize: btn.big ? 34 : 26; color: "white"
            scale: btn.pressed ? 0.82 : 1
            Behavior on scale { SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.005 } }
        }
    }
}
