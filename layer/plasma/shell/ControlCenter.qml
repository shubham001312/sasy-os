pragma ComponentBehavior: Bound
// Sasy control centre for Plasma: slides in from the right. Built only while open (costs nothing when closed).
// - Controls you can arrange: pencil button = Edit (remove, move, make big or small, add more).
//   Your layout is saved in ~/.config/sasy/control-centre.json.
// - Pages (like Windows quick settings): Wi-Fi networks, Bluetooth devices, Sound (output, input, app volumes).
// - Volume goes up to 200%; brightness; music; battery.
// Open/close: `qs -c sasy-shell ipc call cc toggle` (Super+N, the bar's status pill).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Widgets

Scope {
    id: cc
    property bool open: false
    property bool editing: false
    Binding { target: Theme; property: "panelOpen"; value: cc.open }
    property string page: ""                 // "", wifi, bluetooth, sound
    onOpenChanged: { if (!open) { editing = false; page = "" } else { hsStatus.running = true; fwRead.running = true; readNight() } }   // re-check the hotspot on open

    // ================= building blocks
    component RoundBtn: Rectangle {
        id: rb
        property string icon: ""
        property bool on: false
        signal clicked()
        implicitWidth: 40; implicitHeight: 40; radius: 20
        opacity: enabled ? 1 : 0.4
        color: on ? Theme.primary : (rbm.containsMouse ? Theme.cardHover : Theme.card)
        scale: rbm.pressed ? 0.9 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.002 } }
        Text { anchors.centerIn: parent; text: rb.icon; font.family: Theme.icons; font.pixelSize: 20
               color: rb.on ? Theme.textOnPrimary : Theme.textLayer0 }
        MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.clicked() }
    }
    component Icon: MouseArea {
        id: ic
        property string name: ""
        property int size: 24
        implicitWidth: size + 8; implicitHeight: size + 8
        cursorShape: Qt.PointingHandCursor
        Text { anchors.centerIn: parent; text: ic.name; font.family: Theme.icons; font.pixelSize: ic.size; color: Theme.textLayer0
               scale: ic.pressed ? 0.85 : 1 }
    }


    component ListRow: Rectangle {
        id: lr
        property string icon: ""
        property string title: ""
        property string sub: ""
        property string trail: ""
        property bool trailIsText: false
        property bool active: false
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: 52; radius: 26
        color: active ? Theme.secondaryContainer : (lrm.containsMouse ? Theme.cardHover : Theme.card)
        Behavior on color { ColorAnimation { duration: 140 } }
        MouseArea { id: lrm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lr.clicked() }
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
            Text { text: lr.icon; font.family: Theme.icons; font.pixelSize: 22; color: lr.active ? Theme.textOnSecondary : Theme.textLayer0 }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                Text { Layout.fillWidth: true; text: lr.title; elide: Text.ElideRight; font.family: Theme.font; font.pixelSize: 14
                       color: lr.active ? Theme.textOnSecondary : Theme.textLayer0 }
                Text { Layout.fillWidth: true; visible: lr.sub !== ""; text: lr.sub; elide: Text.ElideRight
                       font.family: Theme.font; font.pixelSize: 11; color: lr.active ? Theme.onSecondarySoft : Theme.dim }
            }
            Text { visible: lr.trail !== ""; text: lr.trail; color: Theme.dim
                   font.family: lr.trailIsText ? Theme.font : Theme.icons; font.pixelSize: lr.trailIsText ? 12 : 16 }
        }
    }
    component Switch: Rectangle {
        id: sw
        property string label: ""
        property bool on: false
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: 48; radius: 24; color: Theme.card
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.clicked() }
        Text { anchors.left: parent.left; anchors.leftMargin: 18; anchors.verticalCenter: parent.verticalCenter
               text: sw.label; color: Theme.text; font.family: Theme.font; font.pixelSize: 14 }
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
            width: 46; height: 26; radius: 13
            color: sw.on ? Theme.primary : Theme.layer3
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter
                x: sw.on ? parent.width - width - 3 : 3
                color: sw.on ? Theme.textOnPrimary : Theme.subtext
                Behavior on x { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.3 } }
            }
        }
    }
    component TextBtn: Rectangle {
        id: tb
        property string text: ""
        signal clicked()
        implicitWidth: tbt.implicitWidth + 28; implicitHeight: 36; radius: 18
        color: tbm.containsMouse ? Theme.layer2Hover : Theme.layer2
        Text { id: tbt; anchors.centerIn: parent; text: tb.text; color: Theme.primary; font.family: Theme.font; font.pixelSize: 13 }
        MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tb.clicked() }
    }
    component Badge: Rectangle {
        id: bd
        property string icon: ""
        property bool danger: false
        signal clicked()
        z: 5
        width: 22; height: 22; radius: 11
        color: danger ? Theme.danger : Theme.layer3
        border.width: 1; border.color: Theme.layer0
        Text { anchors.centerIn: parent; text: bd.icon; font.family: Theme.icons; font.pixelSize: 16
               color: bd.danger ? Theme.onDanger : Theme.textLayer0 }
        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: bd.clicked() }
    }
    // a row of choices, one picked (ASUS page)
    component Segments: Rectangle {
        id: seg
        property var options: []
        property string current: ""
        signal picked(string value)
        Layout.fillWidth: true
        implicitHeight: 42; radius: 21; color: Theme.card
        Row {
            anchors.fill: parent; anchors.margins: 4
            spacing: 4
            Repeater {
                model: seg.options
                Rectangle {
                    id: opt
                    required property string modelData
                    readonly property bool on: seg.current === modelData
                    width: (parent.width - (seg.options.length - 1) * 4) / seg.options.length; height: parent.height
                    radius: height / 2
                    color: on ? Theme.primary : (optMa.containsMouse ? Theme.cardHover : "transparent")
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Text { anchors.centerIn: parent; text: opt.modelData; font.family: Theme.font; font.pixelSize: 13
                           color: opt.on ? Theme.textOnPrimary : Theme.textLayer0 }
                    MouseArea { id: optMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: seg.picked(opt.modelData) }
                }
            }
        }
    }
    component PageTop: RowLayout {
        id: ph
        property string title: ""
        property string action: ""            // optional button on the right
        property bool actionOn: false
        property bool actionEnabled: true
        signal acted()
        Layout.fillWidth: true
        spacing: 8
        // inside the Settings app (no panel page open) the page has its own title there: hide this one
        RoundBtn { visible: cc.page !== ""; icon: "arrow_back"; onClicked: cc.page = "" }
        Text { visible: cc.page !== ""; Layout.fillWidth: true; text: ph.title; color: Theme.text; font.family: Theme.font; font.pixelSize: 22 }
        Item { visible: cc.page === ""; Layout.fillWidth: true }
        RoundBtn { visible: ph.action !== ""; icon: ph.action; on: ph.actionOn; enabled: ph.actionEnabled; onClicked: ph.acted() }
    }
    component Toggle: Rectangle {
        id: t
        property string icon: ""
        property string title: ""
        property string sub: ""
        property bool on: false
        property bool wide: true
        property bool hasPage: false
        signal clicked()
        signal more()
        anchors.fill: parent
        radius: wide ? 31 : Theme.radiusNormal
        opacity: enabled ? 1 : 0.4
        color: on ? Theme.primary : (ma.containsMouse ? Theme.cardHover : Theme.card)
        Behavior on color { ColorAnimation { duration: 160 } }
        scale: ma.pressed ? 0.95 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.002 } }
        MouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => (e.button === Qt.RightButton && t.hasPage) ? t.more() : t.clicked()
        }
        // small: icon only
        Text { visible: !t.wide; anchors.centerIn: parent; text: t.icon; font.family: Theme.icons; font.pixelSize: 24
               color: t.on ? Theme.textOnPrimary : Theme.textLayer0 }
        // big: icon, name, state, and an arrow for its page
        RowLayout {
            visible: t.wide
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 10
            Rectangle {
                implicitWidth: 38; implicitHeight: 38; radius: 19
                color: t.on ? Theme.onPrimaryTint : Theme.softTint
                Text { anchors.centerIn: parent; text: t.icon; font.family: Theme.icons; font.pixelSize: 21
                       color: t.on ? Theme.textOnPrimary : Theme.textLayer0 }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                Text { Layout.fillWidth: true; text: t.title; elide: Text.ElideRight; color: t.on ? Theme.textOnPrimary : Theme.textLayer0
                       font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { Layout.fillWidth: true; text: t.sub; elide: Text.ElideRight; color: t.on ? Theme.onPrimarySoft : Theme.dim
                       font.family: Theme.font; font.pixelSize: 11 }
            }
            Rectangle {
                visible: t.hasPage
                implicitWidth: 30; implicitHeight: 30; radius: 15
                color: arrow.containsMouse ? (t.on ? Theme.onPrimaryTint : Theme.softTint) : "transparent"
                Text { anchors.centerIn: parent; text: "chevron_right"; font.family: Theme.icons; font.pixelSize: 20
                       color: t.on ? Theme.textOnPrimary : Theme.textLayer0 }
                MouseArea { id: arrow; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.more() }
            }
        }
    }
    component Slider: Rectangle {
        id: s
        property string icon: ""
        property real value: 0
        property real max: 1                    // 2 = up to 200%
        property bool more: false
        signal moved(real v)
        signal iconClicked()
        signal moreClicked()
        readonly property real frac: Math.max(0, Math.min(1, value / max))
        readonly property real trackW: width - (more ? 44 : 0)
        Layout.fillWidth: true
        implicitHeight: 48
        radius: 24; color: Theme.card; clip: true
        Rectangle {
            width: Math.max(48, s.trackW * s.frac); height: parent.height; radius: 24
            color: s.value > 1.001 ? Theme.boost : Theme.primary        // above 100%: a deeper lilac "boost"
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        Rectangle {   // 100% mark when the slider goes past it
            visible: s.max > 1
            x: s.trackW / s.max - 1; width: 2; height: 16; radius: 1
            anchors.verticalCenter: parent.verticalCenter
            color: s.frac * s.max > 1 ? Theme.onPrimaryTint : Theme.outlineVariant
        }
        MouseArea {
            width: s.trackW; height: parent.height; cursorShape: Qt.PointingHandCursor
            function at(x) {
                let v = Math.max(0, Math.min(1, x / width)) * s.max
                if (s.max > 1 && Math.abs(v - 1) < 0.04) v = 1          // a gentle stop at 100%
                return v
            }
            onPressed: e => { if (e.x < 48) return; s.moved(at(e.x)) }
            onPositionChanged: e => { if (pressed && e.x >= 48) s.moved(at(e.x)) }
            onClicked: e => { if (e.x < 48) s.iconClicked() }
            onWheel: w => s.moved(Math.max(0, Math.min(s.max, s.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
        Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: s.icon
               font.family: Theme.icons; font.pixelSize: 22; color: s.frac > 0.06 ? Theme.textOnPrimary : Theme.textLayer0 }
        Text { anchors.right: parent.right; anchors.rightMargin: s.more ? 50 : 16; anchors.verticalCenter: parent.verticalCenter
               text: Math.round(s.value * 100) + "%"; font.family: Theme.font; font.pixelSize: 12
               color: s.frac > 0.86 ? Theme.textOnPrimary : Theme.dim }
        Rectangle {
            visible: s.more
            anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: moreMa.containsMouse ? Theme.cardHover : "transparent"
            Text { anchors.centerIn: parent; text: "chevron_right"; font.family: Theme.icons; font.pixelSize: 22; color: Theme.textLayer0 }
            MouseArea { id: moreMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.moreClicked() }
        }
    }
    Connections { target: Bridge; function onKey(name) { if (name === "cc") cc.open = !cc.open; else if (name === "dismiss") cc.open = false } }

    IpcHandler {
        target: "cc"
        function toggle(): void { cc.open = !cc.open }
        function show(): void { cc.open = true }
        function hide(): void { cc.open = false }
        function isOpen(): bool { return cc.open }
        function toggleNight(): void { cc.toggleNight() }
        function openPage(name: string): void { cc.page = name; cc.open = true }
    }

    // ================= layout you can change (saved to ~/.config/sasy/control-centre.json)
    readonly property var catalog: ({
        wifi: "Wi-Fi", bluetooth: "Bluetooth", dnd: "Do Not Disturb", night: "Night Light", power: "Power Mode",
        vpn: "VPN", adblock: "Ad Block", caffeine: "Caffeine", mic: "Microphone", game: "Game Mode",
        airplane: "Airplane Mode", refresh: "Refresh Rate", kbd: "Keyboard Light", picker: "Colour Picker",
        screenshot: "Screenshot", hotspot: "Hotspot", theme: "Dark Mode", asus: "ASUS", network: "Network Safety", tiling: "Auto-arrange"
    })
    readonly property var defaults: [
        { k: "wifi", w: 2 }, { k: "bluetooth", w: 2 },
        { k: "theme", w: 1 }, { k: "dnd", w: 1 }, { k: "night", w: 1 }, { k: "caffeine", w: 1 }, { k: "mic", w: 1 },
        { k: "power", w: 2 }, { k: "vpn", w: 1 }, { k: "adblock", w: 1 },
        { k: "game", w: 1 }, { k: "refresh", w: 1 }, { k: "kbd", w: 1 }, { k: "picker", w: 1 },
        { k: "screenshot", w: 1 }, { k: "airplane", w: 1 }, { k: "hotspot", w: 2 }, { k: "asus", w: 2 }, { k: "network", w: 2 }, { k: "tiling", w: 1 }
    ]
    property var tiles: defaults
    property bool showMusic: true
    property bool showBattery: true
    readonly property var hidden: Object.keys(catalog).filter(k => !tiles.some(t => t.k === k))

    readonly property string cfgPath: Quickshell.env("HOME") + "/.config/sasy/control-centre.json"
    FileView {
        id: cfg
        path: cc.cfgPath
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (Array.isArray(j.tiles)) {
                    const known = j.known ?? j.tiles.map(t => t.k)
                    const fresh = cc.defaults.filter(d => !known.includes(d.k))
                    cc.tiles = j.tiles.filter(t => cc.catalog[t.k] !== undefined).concat(fresh)
                }
                cc.showMusic = j.music ?? true
                cc.showBattery = j.battery ?? true
            } catch (e) {}
        }
    }
    function save() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", cfgPath,
            JSON.stringify({ tiles: tiles, known: Object.keys(catalog), music: showMusic, battery: showBattery }, null, 1)])
    }
    function removeTile(k) { tiles = tiles.filter(t => t.k !== k); save() }
    function addTile(k) { tiles = tiles.concat([{ k: k, w: 1 }]); save() }
    function resizeTile(k) { tiles = tiles.map(t => t.k === k ? { k: k, w: t.w === 2 ? 1 : 2 } : t); save() }
    function moveTile(k, by) {
        const l = tiles.slice(), i = l.findIndex(t => t.k === k), j = Math.max(0, Math.min(l.length - 1, i + by))
        l.splice(j, 0, l.splice(i, 1)[0]); tiles = l; save()
    }
    function reset() { tiles = defaults; showMusic = true; showBattery = true; save() }

    // ================= state that lives on after the panel closes
    // Night Light (KWin's own), shared with the bar's button. KWin only follows the setting when it is written
    // with --notify (found 9 Dec 2026), and its real state is read from KWin, not from the file.
    property bool night: false
    property int nightTemp: 4300              // warmth in kelvin: lower = warmer
    property bool nightOnlyAtNight: false     // on: follows sunset/sunrise (KWin "DarkLight"); off: always warm
    function readNight() { nightRead.running = true }
    Process {
        id: nightRead
        running: true
        command: ["sh", "-c", "qdbus6 org.kde.KWin /org/kde/KWin/NightLight org.freedesktop.DBus.Properties.Get org.kde.KWin.NightLight enabled; "
                  + "kreadconfig6 --file kwinrc --group NightColor --key NightTemperature --default 4300; "
                  + "kreadconfig6 --file kwinrc --group NightColor --key Mode --default Constant"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n")
            cc.night = l[0] === "true"; cc.nightTemp = Number(l[1]) || 4300; cc.nightOnlyAtNight = l[2] === "DarkLight"
        } }
    }
    function writeNight() {
        Quickshell.execDetached(["sh", "-c", 'W="kwriteconfig6 --notify --file kwinrc --group NightColor --key"; '
            + '$W Mode "$1" && $W NightTemperature "$2" && $W Active "$3"', "sh",
            nightOnlyAtNight ? "DarkLight" : "Constant", String(nightTemp), String(night)])
    }
    function toggleNight() {
        night = !night; writeNight()
        Events.info("nightlight", night ? "Night Light on" : "Night Light off", night ? "Warmer colours, easier on the eyes" : "")
    }
    // Caffeine: keep the screen awake
    property bool caffeine: false
    Process {
        running: cc.caffeine
        command: ["systemd-inhibit", "--what=idle", "--who=Sasy", "--why=Caffeine is on", "sleep", "infinity"]
    }
    // Do Not Disturb: Plasma holds back pop-ups while bridge/dnd.py runs
    property bool dnd: false
    // Do Not Disturb: Sasy receives notifications itself (Notifs.qml), so DND just keeps them out of the island
    onDndChanged: Notifs.dnd = dnd
    // Game Mode: no window animations, no blur, Performance power mode
    property bool game: false
    Process {
        running: true
        command: ["kreadconfig6", "--file", "kwinrc", "--group", "KDE", "--key", "AnimationDurationFactor"]
        stdout: StdioCollector { onStreamFinished: cc.game = text.trim() === "0" }
    }
    function toggleGame() {
        game = !game
        if (game) PowerProfiles.profile = PowerProfile.Performance
        Quickshell.execDetached(["sh", "-c",
            "kwriteconfig6 --file kwinrc --group KDE --key AnimationDurationFactor " + (game ? "0" : "0.5")
            + " && qdbus6 org.kde.KWin /KWin reconfigure && qdbus6 org.kde.KWin /Effects "
            + (game ? "unloadEffect" : "loadEffect") + " blur"])
    }
    // Refresh rate 144 / 60 Hz (60 saves battery)
    property int hz: 144
    property string output: "eDP-1"
    function readScreen() { screenProc.running = true }
    Process {
        id: screenProc
        running: true
        command: ["sh", "-c", "kscreen-doctor -o | sed 's/\\x1b\\[[0-9;]*m//g'"]
        stdout: StdioCollector { onStreamFinished: {
            const o = text.match(/Output: \d+ (\S+)/); if (o) cc.output = o[1]
            const m = text.match(/@([\d.]+)\*/); if (m) cc.hz = Math.round(Number(m[1]))
        } }
    }
    function toggleHz() {
        const to = hz > 60 ? 60 : 144
        hz = to
        run(["kscreen-doctor", "output." + output + ".mode.1920x1080@" + to], () => readScreen())
    }
    // Volume safety: above 100% is a software boost. When the output changes (headphones plugged in,
    // Bluetooth, HDMI), a boosted volume drops back to 100% so a boost never blasts into your ears.
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: cc.sink ? [cc.sink] : [] }
    property var lastSink: null
    onSinkChanged: { if (lastSink !== null) safeVol.restart(); lastSink = sink }
    Timer { id: safeVol; interval: 400; onTriggered: if ((cc.sink?.audio?.volume ?? 0) > 1) cc.sink.audio.volume = 1 }

    // Hotspot while staying on Wi-Fi (sasy-hotspot; set up once with ./sasy-root.sh hotspot)
    property bool hotspot: false
    property bool hotspotBusy: false
    property string hotspotMsg: ""
    Process {
        id: hsStatus
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/sasy-hotspot", "status"]
        stdout: StdioCollector { onStreamFinished: cc.hotspot = text.trim() === "on" }
    }
    Process {
        id: hsSet
        stdout: StdioCollector { id: hsOut }
        onExited: code => {
            cc.hotspotBusy = false
            const t = hsOut.text.trim().split("\n").pop()
            cc.hotspotMsg = code === 0 ? "" : t
            hsStatus.running = true
        }
        onRunningChanged: if (!running) hsStuck.restart()
    }
    Timer { id: hsStuck; interval: 300; onTriggered: if (cc.hotspotBusy) { cc.hotspotBusy = false; cc.hotspotMsg = "Hotspot helper missing: run ./sasy.sh" } }
    function toggleHotspot() {
        if (hotspotBusy) return
        hotspotBusy = true; hotspotMsg = ""
        hsSet.command = [Quickshell.env("HOME") + "/.local/bin/sasy-hotspot", hotspot ? "off" : "on"]
        hsSet.running = true
    }

    // Keyboard light (ASUS), 4 steps
    property int kbd: 0
    property int kbdMax: 3
    Process {
        id: kbdProc
        running: true
        command: ["brightnessctl", "-m", "-d", "asus::kbd_backlight"]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(","); if (f.length >= 5) { cc.kbd = Number(f[2]); cc.kbdMax = Number(f[4]) }
        } }
    }
    function cycleKbd() {
        kbd = (kbd + 1) % (kbdMax + 1)
        run(["brightnessctl", "-q", "-d", "asus::kbd_backlight", "set", String(kbd)])
    }
    // Colour picker: KWin's own; the colour is copied as #rrggbb (the island shows it)
    function pickColour() {
        open = false
        pickDelay.start()
    }
    Timer { id: pickDelay; interval: 350; onTriggered: Quickshell.execDetached(["sh", "-c",
        'v=$(gdbus call --session -d org.kde.KWin -o /ColorPicker -m org.kde.kwin.ColorPicker.pick | grep -o "[0-9]\\{4,\\}" | head -n 1) '
        + '&& [ -n "$v" ] && printf "#%06x" $((v & 0xFFFFFF)) | wl-copy'] ) }

    // ================= the panel
    LazyLoader {
        id: loader
        active: cc.open || panelAlive
        property bool panelAlive: false

        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-control"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            anchors { top: true; bottom: true; left: true; right: true }

            // click anywhere outside the card to close
            MouseArea { anchors.fill: parent; onClicked: cc.open = false }

            // slide + fade in; stay built until the closing animation ends
            property real shown: cc.open ? 1 : 0
            Behavior on shown { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.002 } }
            Component.onCompleted: loader.panelAlive = true
            onShownChanged: if (shown < 0.01 && !cc.open) loader.panelAlive = false

            Rectangle {
                id: card
                width: 420
                anchors.top: parent.top; anchors.right: parent.right
                anchors.margins: 10; anchors.topMargin: 52
                height: Math.min(col.implicitHeight + 32, parent.height - 62)
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                anchors.rightMargin: 10 - (1 - win.shown) * 60
                opacity: Math.min(1, win.shown * 1.4)
                radius: Theme.radius
                color: Theme.layer0
                border.width: 1; border.color: Theme.layer0Border
                focus: true
                Keys.onEscapePressed: cc.page !== "" ? cc.page = "" : cc.editing ? cc.editing = false : cc.open = false
                MouseArea { anchors.fill: parent }       // clicks on the card do not close it

                Flickable {
                    anchors.fill: parent; anchors.margins: 16
                    contentHeight: col.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: col
                        width: parent.width
                        spacing: 14

                        // main view
                        Header { visible: cc.page === "" }
                        Tiles { visible: cc.page === "" }
                        AddList { visible: cc.page === "" && cc.editing }
                        Sliders { visible: cc.page === "" && !cc.editing }
                        Music { visible: cc.page === "" && !cc.editing && cc.showMusic && player !== null }
                        NotifList { visible: cc.page === "" && !cc.editing && Notifs.list.length > 0 }
                        BatteryRow { visible: cc.page === "" && !cc.editing && cc.showBattery && dev.isLaptopBattery }

                        // pages
                        Loader {
                            Layout.fillWidth: true
                            active: cc.page !== ""
                            visible: active
                            sourceComponent: cc.page === "wifi" ? wifiPage : cc.page === "bluetooth" ? btPage
                                           : cc.page === "hotspot" ? hotspotPage : cc.page === "asus" ? asusPage : cc.page === "night" ? nightPage : soundPage
                        }
                    }
                }
            }
        }
    }

    // ---------- header: time, date, edit, settings, lock, power
    component Header: RowLayout {
        Layout.fillWidth: true
        SystemClock { id: clk; precision: SystemClock.Minutes }
        ColumnLayout {
            spacing: -2
            Text { text: cc.editing ? "Edit controls" : Qt.formatDateTime(clk.date, "hh:mm"); color: Theme.text
                   font.family: Theme.font; font.pixelSize: cc.editing ? 24 : 34; font.weight: 400 }
            Text { text: cc.editing ? "Tap to make big or small" : Qt.formatDateTime(clk.date, "dddd, d MMMM"); color: Theme.dim
                   font.family: Theme.font; font.pixelSize: 13 }
        }
        Item { Layout.fillWidth: true }
        RoundBtn { icon: cc.editing ? "check" : "edit"; on: cc.editing; onClicked: cc.editing = !cc.editing }
        RoundBtn { visible: !cc.editing; icon: "settings"; onClicked: { cc.open = false; Quickshell.execDetached(["qs", "-c", "sasy-shell", "ipc", "call", "settings", "launch"]) } }
        RoundBtn { visible: !cc.editing; icon: "lock"; onClicked: { cc.open = false; run(["loginctl", "lock-session"]) } }
        RoundBtn { visible: !cc.editing; icon: "power_settings_new"
                   onClicked: { cc.open = false; Quickshell.execDetached(["qs", "-c", "sasy-shell", "ipc", "call", "power", "toggle"]) } }
    }

    // ---------- the controls: 4 columns, big ones take 2
    component Tiles: GridLayout {
        Layout.fillWidth: true
        columns: 4; rowSpacing: 10; columnSpacing: 10
        Repeater {
            model: cc.tiles
            Item {
                id: slot
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.columnSpan: modelData.w
                Layout.preferredWidth: modelData.w === 2 ? 200 : 90
                implicitHeight: 62
                Loader {
                    anchors.fill: parent
                    sourceComponent: tileFor(slot.modelData.k)
                    onLoaded: item.wide = Qt.binding(() => slot.modelData.w === 2)
                }
                // edit mode: tap = big/small, badges = remove, move
                MouseArea { anchors.fill: parent; visible: cc.editing; cursorShape: Qt.PointingHandCursor
                            onClicked: cc.resizeTile(slot.modelData.k) }
                Badge { visible: cc.editing; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: -4
                        icon: "remove"; danger: true; onClicked: cc.removeTile(slot.modelData.k) }
                Badge { visible: cc.editing && slot.index > 0; anchors.left: parent.left; anchors.bottom: parent.bottom
                        anchors.margins: -4; icon: "chevron_left"; onClicked: cc.moveTile(slot.modelData.k, -1) }
                Badge { visible: cc.editing && slot.index < cc.tiles.length - 1; anchors.right: parent.right
                        anchors.bottom: parent.bottom; anchors.margins: -4; icon: "chevron_right"
                        onClicked: cc.moveTile(slot.modelData.k, 1) }
                // a soft wiggle while editing
                rotation: cc.editing ? (index % 2 ? 0.8 : -0.8) : 0
                Behavior on rotation { NumberAnimation { duration: 160 } }
            }
        }
    }
    // the pages, for the Settings app too
    function pageFor(name) {
        return ({ wifi: wifiPage, bluetooth: btPage, hotspot: hotspotPage, sound: soundPage, asus: asusPage, night: nightPage })[name] ?? null
    }
    function setNetworkMode(mode) { run(["sudo", "-n", "/usr/local/bin/sasy-firewall", mode], () => fwRead.running = true) }
    function tileFor(k) {
        return ({ wifi: tWifi, bluetooth: tBt, dnd: tDnd, night: tNight, power: tPower, vpn: tVpn, adblock: tAds,
                  caffeine: tCaf, mic: tMic, game: tGame, airplane: tAir, refresh: tHz, kbd: tKbd, picker: tPick,
                  screenshot: tShot, hotspot: tHotspot, theme: tTheme, asus: tAsus, network: tNet, tiling: tTile })[k] ?? null
    }

    // ---------- edit mode: controls you can add, and what else to show
    component AddList: ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        Text { visible: cc.hidden.length > 0; text: "Add controls"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: cc.hidden
                Rectangle {
                    id: chip
                    required property string modelData
                    width: chipRow.implicitWidth + 24; height: 36; radius: 18
                    color: chipMa.containsMouse ? Theme.layer2Hover : Theme.layer2
                    Row { id: chipRow; anchors.centerIn: parent; spacing: 6
                        Text { text: "add"; font.family: Theme.icons; font.pixelSize: 18; color: Theme.primary }
                        Text { text: cc.catalog[chip.modelData]; color: Theme.text; font.family: Theme.font; font.pixelSize: 13
                               anchors.verticalCenter: parent.verticalCenter } }
                    MouseArea { id: chipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: cc.addTile(chip.modelData) }
                }
            }
        }
        Text { text: "Also show"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13; topPadding: 4 }
        Switch { label: "Music player"; on: cc.showMusic; onClicked: { cc.showMusic = !cc.showMusic; cc.save() } }
        Switch { label: "Battery"; on: cc.showBattery; onClicked: { cc.showBattery = !cc.showBattery; cc.save() } }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            TextBtn { text: "Reset to default"; onClicked: cc.reset() }
        }
    }

    // ================= the controls
    Component { id: tWifi
        Toggle {
            readonly property var dev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
            readonly property var net: dev?.networks?.values?.find(n => n.connected) ?? null
            icon: Networking.wifiEnabled ? "wifi" : "wifi_off"; title: "Wi-Fi"
            sub: !Networking.wifiEnabled ? "Off" : (net?.name ?? "Not connected")
            on: Networking.wifiEnabled; hasPage: true
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            onMore: cc.page = "wifi"
        }
    }
    Component { id: tBt
        Toggle {
            readonly property var bt: Bluetooth.defaultAdapter
            readonly property var dev: Bluetooth.devices.values.find(d => d.connected) ?? null
            icon: (bt?.enabled ?? false) ? "bluetooth" : "bluetooth_disabled"; title: "Bluetooth"
            sub: !(bt?.enabled ?? false) ? "Off" : (dev?.name ?? "On")
            on: bt?.enabled ?? false; hasPage: true
            enabled: bt !== null
            onClicked: bt.enabled = !bt.enabled
            onMore: cc.page = "bluetooth"
        }
    }
    Component { id: tDnd
        Toggle { icon: cc.dnd ? "do_not_disturb_on" : "do_not_disturb_off"; title: "Do Not Disturb"
                 sub: cc.dnd ? "Pop-ups hidden" : "Off"; on: cc.dnd
                 onClicked: { cc.dnd = !cc.dnd; Events.info(cc.dnd ? "do_not_disturb_on" : "do_not_disturb_off", cc.dnd ? "Do Not Disturb on" : "Do Not Disturb off", "") } }
    }
    Component { id: tNight
        Toggle { icon: "nightlight"; title: "Night Light"; hasPage: true
                 sub: !cc.night ? "Off" : cc.nightOnlyAtNight ? "On at night" : "On"; on: cc.night
                 onClicked: cc.toggleNight(); onMore: cc.page = "night" }
    }
    Component { id: tCaf
        Toggle { icon: "coffee"; title: "Caffeine"; sub: cc.caffeine ? "Screen stays on" : "Off"; on: cc.caffeine
                 onClicked: { cc.caffeine = !cc.caffeine; Events.info("coffee", cc.caffeine ? "Caffeine on" : "Caffeine off", cc.caffeine ? "The screen stays awake" : "") } }
    }
    Component { id: tPower
        Toggle {
            readonly property int p: PowerProfiles.profile
            icon: p === PowerProfile.Performance ? "bolt" : p === PowerProfile.PowerSaver ? "eco" : "balance"
            title: "Power Mode"
            sub: p === PowerProfile.Performance ? "Performance" : p === PowerProfile.PowerSaver ? "Battery saver" : "Balanced"
            on: p !== PowerProfile.Balanced
            onClicked: PowerProfiles.profile = p === PowerProfile.Balanced ? PowerProfile.Performance
                : p === PowerProfile.Performance ? PowerProfile.PowerSaver : PowerProfile.Balanced
        }
    }
    Component { id: tVpn
        Toggle {
            id: vpn
            icon: "vpn_key"; title: "VPN"
            property string state: "…"
            sub: state; on: state === "Connected"
            onClicked: run(["warp-cli", on ? "disconnect" : "connect"], () => vpnCheck.running = true)
            Process {
                id: vpnCheck; running: true
                command: ["timeout", "4", "warp-cli", "status"]
                stdout: StdioCollector { onStreamFinished: {
                    const t = text
                    vpn.state = /Connected/.test(t) && !/Disconnected/.test(t) ? "Connected"
                        : /Connecting/.test(t) ? "Connecting…"
                        : /Registration|Terms|TOS/i.test(t) ? "Needs setup" : t.length ? "Off" : "Not available"
                } }
            }
            Timer { interval: 1500; running: vpn.state === "Connecting…"; repeat: true; onTriggered: vpnCheck.running = true }
        }
    }
    Component { id: tAds
        Toggle {
            id: ads
            icon: "block"; title: "Ad Block"
            property bool active: false
            sub: active ? "On" : "Off"; on: active
            onClicked: run(["sudo", "-n", "/usr/local/bin/sasy-adblock", active ? "off" : "on"], () => adsCheck.running = true)
            Process {
                id: adsCheck; running: true
                command: ["sh", "-c", "/usr/local/bin/sasy-adblock status 2>/dev/null"]
                stdout: StdioCollector { onStreamFinished: ads.active = /\bon\b/i.test(text) }
            }
        }
    }
    Component { id: tMic
        Toggle {
            id: mic
            readonly property var src: Pipewire.defaultAudioSource
            PwObjectTracker { objects: mic.src ? [mic.src] : [] }
            readonly property bool muted: mic.src?.audio?.muted ?? true
            icon: muted ? "mic_off" : "mic"; title: "Microphone"
            sub: mic.src === null ? "Not found" : muted ? "Muted" : "On"
            on: !muted && mic.src !== null
            enabled: mic.src !== null; hasPage: true
            onClicked: if (mic.src?.audio) mic.src.audio.muted = !mic.src.audio.muted
            onMore: cc.page = "sound"
        }
    }
    Component { id: tGame
        Toggle { icon: "sports_esports"; title: "Game Mode"; sub: cc.game ? "No animations, full power" : "Off"
                 on: cc.game; onClicked: { cc.toggleGame(); Events.info("sports_esports", cc.game ? "Game Mode on" : "Game Mode off", cc.game ? "No animations, full power" : "") } }
    }
    Component { id: tAir
        Toggle {
            readonly property var bt: Bluetooth.defaultAdapter
            readonly property bool active: !Networking.wifiEnabled && !(bt?.enabled ?? false)
            icon: "flight"; title: "Airplane Mode"; sub: active ? "Wi-Fi and Bluetooth off" : "Off"; on: active
            onClicked: { const to = active; Networking.wifiEnabled = to; if (bt) bt.enabled = to }
        }
    }
    Component { id: tHz
        Toggle { icon: cc.hz > 60 ? "speed" : "battery_saver"; title: cc.hz + " Hz"
                 sub: cc.hz > 60 ? "Smooth" : "Saves battery"; on: cc.hz > 60; onClicked: cc.toggleHz() }
    }
    Component { id: tKbd
        Toggle { icon: "keyboard"; title: "Keyboard Light"; sub: cc.kbd === 0 ? "Off" : "Level " + cc.kbd + " of " + cc.kbdMax
                 on: cc.kbd > 0; onClicked: cc.cycleKbd() }
    }
    Component { id: tHotspot
        Toggle { icon: "wifi_tethering"; title: "Hotspot"; hasPage: true
                 sub: cc.hotspotBusy ? (cc.hotspot ? "Turning off…" : "Starting…") : cc.hotspotMsg !== "" ? cc.hotspotMsg
                      : cc.hotspot ? "Sharing your Wi-Fi" : "Off"
                 on: cc.hotspot; onClicked: cc.toggleHotspot(); onMore: cc.page = "hotspot" }
    }
    // ---------- ASUS (asusctl; asusd runs as a system service, so no password is needed)
    property string asusProfile: ""
    onAsusProfileChanged: if (asusProfileSeen) Events.info(asusProfile === "Performance" ? "bolt" : asusProfile === "Quiet" ? "eco" : "balance",
                                                          asusProfile + " mode", asusProfile === "Performance" ? "Full power" : asusProfile === "Quiet" ? "Cool and silent" : "")
    property bool asusProfileSeen: false
    Timer { running: true; interval: 3000; onTriggered: cc.asusProfileSeen = true }
    property string kbdColour: "3d50c8"          // keyboard light colour, Sasy sapphire by default
    Process {
        id: asusProfileRead
        running: true
        command: ["asusctl", "profile", "get"]
        stdout: StdioCollector { onStreamFinished: { const m = text.match(/Active profile: (\w+)/); if (m) cc.asusProfile = m[1] } }
    }
    Component { id: tAsus
        Toggle { icon: "sports_esports"; title: "ASUS"
                 sub: cc.asusProfile !== "" ? cc.asusProfile + " mode" : "Performance, fans, keyboard"
                 on: cc.asusProfile === "Performance"; hasPage: true
                 onClicked: run(["asusctl", "profile", "next"], () => asusProfileRead.running = true)
                 onMore: cc.page = "asus" }
    }
    // ---------- Sasy firewall: is this network Home (trusted) or Public? (sasy-firewall, ./sasy-root.sh firewall)
    property string fwMode: ""          // "", home, public
    property string fwNet: ""
    Process {
        id: fwRead
        running: true
        command: ["sudo", "-n", "/usr/local/bin/sasy-firewall", "status"]
        stdout: StdioCollector { onStreamFinished: {
            const m = text.match(/mode=(\w+)/), n = text.match(/network=(.*)/), a = /active=yes/.test(text)
            cc.fwMode = a && m ? m[1] : ""; cc.fwNet = n ? n[1].trim() : ""
        } }
    }
    Component { id: tNet
        Toggle { icon: cc.fwMode === "home" ? "home" : cc.fwMode === "public" ? "shield" : "shield_question"
                 title: cc.fwMode === "home" ? "Home network" : cc.fwMode === "public" ? "Public network" : "Firewall"
                 sub: cc.fwMode === "" ? "Not set up" : cc.fwMode === "home" ? "Trusted · sharing allowed" : "Protected · sharing blocked"
                 on: cc.fwMode === "public"
                 onClicked: if (cc.fwMode !== "") run(["sudo", "-n", "/usr/local/bin/sasy-firewall", cc.fwMode === "home" ? "public" : "home"],
                                                      () => fwRead.running = true) }
    }
    // ---------- Auto-arrange windows (Krohnkite tiling). Off: windows keep the size and place you give them
    property bool tiling: false
    Process {
        running: true
        command: ["kreadconfig6", "--file", "kwinrc", "--group", "Plugins", "--key", "krohnkiteEnabled"]
        stdout: StdioCollector { onStreamFinished: cc.tiling = text.trim() === "true" }
    }
    function toggleTiling() {
        tiling = !tiling
        Quickshell.execDetached(["sh", "-c", "kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled " + tiling
                                 + " && qdbus6 org.kde.KWin /KWin reconfigure"])
    }
    Component { id: tTile
        Toggle { icon: cc.tiling ? "grid_view" : "select_window"; title: "Auto-arrange"
                 sub: cc.tiling ? "Windows are arranged for you" : "You place and size windows"
                 on: cc.tiling; onClicked: { cc.toggleTiling(); Events.info("grid_view", cc.tiling ? "Auto-arrange on" : "Auto-arrange off", "") } }
    }
    Component { id: tTheme
        Toggle { icon: Theme.dark ? "dark_mode" : "light_mode"; title: Theme.dark ? "Dark Mode" : "Light Mode"
                 sub: Theme.dark ? "On" : "Off"; on: Theme.dark
                 onClicked: { cc.open = false; Events.themeToggle() } }
    }
    Component { id: tPick
        Toggle { icon: "colorize"; title: "Colour Picker"; sub: "Copies the colour"; onClicked: cc.pickColour() }
    }
    Component { id: tShot
        Toggle { icon: "screenshot_region"; title: "Screenshot"; sub: "Drag over an area"
                 onClicked: { cc.open = false; shotDelay.start() } }
    }
    Timer { id: shotDelay; interval: 350; onTriggered: Quickshell.execDetached(["qs", "-c", "sasy-shell", "ipc", "call", "screenshot", "region"]) }

    // ---------- volume (to 200%) and brightness
    component Sliders: ColumnLayout {
        id: sl
        Layout.fillWidth: true
        spacing: 10
        readonly property var sink: Pipewire.defaultAudioSink
        PwObjectTracker { objects: sl.sink ? [sl.sink] : [] }
        Slider {
            icon: (sl.sink?.audio?.muted ?? false) || value < 0.01 ? "volume_off" : value < 0.5 ? "volume_down" : "volume_up"
            max: 2
            value: sl.sink?.audio?.volume ?? 0
            more: true
            onMoved: v => { if (sl.sink?.audio) { sl.sink.audio.muted = false; sl.sink.audio.volume = v } }
            onIconClicked: if (sl.sink?.audio) sl.sink.audio.muted = !sl.sink.audio.muted
            onMoreClicked: cc.page = "sound"
        }
        Slider {
            id: bri
            icon: "brightness_6"
            Process {
                running: true
                command: ["brightnessctl", "-m"]
                stdout: StdioCollector { onStreamFinished: {
                    const f = text.trim().split(","); if (f.length >= 5) bri.value = Number(f[2]) / Number(f[4])
                } }
            }
            // set at most every 50 ms while dragging
            property real pending: -1
            Timer { id: briSet; interval: 50; onTriggered: if (bri.pending >= 0) {
                run(["brightnessctl", "-q", "set", Math.max(1, Math.round(bri.pending * 100)) + "%"]); bri.pending = -1 } }
            onMoved: v => { value = v; pending = v; if (!briSet.running) briSet.start() }
        }
    }

    // ---------- music
    component Music: Rectangle {
        id: mu
        readonly property MprisPlayer player: {
            const l = Mpris.players.values.filter(p => (p.trackTitle ?? "").length > 0)
            return l.find(p => p.isPlaying) ?? l[0] ?? null
        }
        Layout.fillWidth: true
        implicitHeight: 76
        radius: Theme.radiusSmall; color: Theme.card
        RowLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 12
            Rectangle {
                implicitWidth: 56; implicitHeight: 56; radius: 12; color: "#222"; clip: true
                Image { anchors.fill: parent; source: mu.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(112, 112) }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                Text { Layout.fillWidth: true; elide: Text.ElideRight; color: Theme.text; text: mu.player?.trackTitle ?? ""
                       font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { Layout.fillWidth: true; elide: Text.ElideRight; color: Theme.dim; text: mu.player?.trackArtist ?? ""
                       font.family: Theme.font; font.pixelSize: 12 }
            }
            Icon { name: "skip_previous"; size: 24; onClicked: mu.player?.previous() }
            Icon { name: (mu.player?.isPlaying ?? false) ? "pause" : "play_arrow"; size: 30; onClicked: mu.player?.togglePlaying() }
            Icon { name: "skip_next"; size: 24; onClicked: mu.player?.next() }
        }
    }

    // ---------- recent notifications (newest first): click opens, × removes, "Clear all"
    component NotifList: ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Notifications"; color: Theme.text
                   font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold }
            TextBtn { text: "Clear all"; onClicked: Notifs.clearAll() }
        }
        Repeater {
            model: Notifs.list.slice(0, 6)
            Rectangle {
                id: nr
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: Math.max(56, ntext.implicitHeight + 18); radius: 18
                color: nma.containsMouse ? Theme.cardHover : Theme.card
                // slide it sideways to remove it (past a third of its width), click to open, × to remove
                property real slide: 0
                transform: Translate { x: nr.slide }
                opacity: 1 - Math.min(1, Math.abs(slide) / (width * 0.6))
                Behavior on slide { enabled: !nma.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            property real startX: 0
                            property bool slid: false
                            onPressed: e => { startX = e.x - nr.slide; slid = false }
                            onPositionChanged: e => { if (pressed) { const d = e.x - startX; if (Math.abs(d) > 8) slid = true; if (slid) nr.slide = d } }
                            onReleased: {
                                if (Math.abs(nr.slide) > nr.width / 3) Notifs.dismiss(nr.modelData)
                                else { const was = slid; nr.slide = 0; if (!was) Notifs.open(nr.modelData) }
                            } }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 12
                    Item {
                        implicitWidth: 32; implicitHeight: 32
                        ClippingRectangle {
                            visible: (nr.modelData.image ?? "") !== ""
                            anchors.fill: parent; radius: 8; color: "transparent"
                            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                    source: { const i = nr.modelData.image ?? ""; return !i ? "" : i.startsWith("/") ? "file://" + i : i } }
                        }
                        IconImage {
                            visible: (nr.modelData.image ?? "") === ""
                            anchors.fill: parent
                            source: Quickshell.iconPath(nr.modelData.appIcon || nr.modelData.desktopEntry || "dialog-information", "dialog-information")
                        }
                    }
                    ColumnLayout {
                        id: ntext
                        Layout.fillWidth: true; spacing: 0
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; color: Theme.text
                               text: nr.modelData.summary || nr.modelData.appName
                               font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; visible: text !== ""; text: nr.modelData.body ?? ""
                               wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                               color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
                    }
                    Rectangle {
                        implicitWidth: 26; implicitHeight: 26; radius: 13
                        color: xma.containsMouse ? Theme.dangerSoft : "transparent"
                        Text { anchors.centerIn: parent; text: "close"; font.family: Theme.icons; font.pixelSize: 16
                               color: xma.containsMouse ? Theme.danger : Theme.dim }
                        MouseArea { id: xma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.dismiss(nr.modelData) }
                    }
                }
            }
        }
    }

    component BatteryRow: RowLayout {
        readonly property var dev: UPower.displayDevice
        readonly property bool charging: dev.state === UPowerDeviceState.Charging
        Layout.fillWidth: true
        Text { text: parent.charging ? "battery_charging_full" : "battery_full"
               font.family: Theme.icons; font.pixelSize: 18; color: parent.charging ? Theme.green : Theme.dim }
        Text { Layout.fillWidth: true; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13
               text: Math.round(dev.percentage * 100) + "%" + (parent.charging ? " · charging" : "")
                     + (!parent.charging && dev.timeToEmpty > 0 ? " · about " + Math.floor(dev.timeToEmpty / 3600) + " h "
                        + Math.round((dev.timeToEmpty % 3600) / 60) + " min left" : "") }
    }

    // ================= pages
    // ---------- Wi-Fi: networks around you; tap to join (asks for the password when needed)
    Component { id: wifiPage
        ColumnLayout {
            id: wp
            spacing: 8
            property var nets: []
            property string busy: ""            // network being joined
            property string askFor: ""          // network that needs a password
            property string error: ""
            property bool triedPassword: false
            function scan(rescan) { scanProc.command = ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list",
                                                        "--rescan", rescan ? "yes" : "auto"]; scanProc.running = true }
            Component.onCompleted: scan(false)
            Process {
                id: scanProc
                stdout: StdioCollector { onStreamFinished: {
                    const seen = {}
                    for (const line of text.split("\n")) {
                        const f = line.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":"))
                        if (f.length < 4 || !f[1]) continue
                        const n = { use: f[0] === "*", ssid: f[1], signal: Number(f[2]), secure: f[3] !== "" && f[3] !== "--" }
                        const o = seen[n.ssid]
                        if (!o) seen[n.ssid] = n
                        else { o.use = o.use || n.use; o.signal = Math.max(o.signal, n.signal) }
                    }
                    wp.nets = Object.values(seen).sort((a, b) => (b.use - a.use) || (b.signal - a.signal))
                } }
            }
            Process {
                id: joinProc
                stdout: StdioCollector { id: joinOut }
                stderr: StdioCollector { id: joinErr }
                onExited: code => {
                    const ssid = wp.busy
                    wp.busy = ""
                    if (code === 0) { wp.askFor = ""; wp.error = ""; wp.scan(false); return }
                    const t = joinErr.text + joinOut.text
                    if (/secrets|password|802-11-wireless-security/i.test(t)) { wp.askFor = ssid; wp.error = wp.triedPassword ? "Wrong password?" : "" }
                    else wp.error = "Could not join " + ssid
                }
            }
            function join(n, password) {
                if (busy !== "" || joinProc.running) return          // one join at a time, or results get mixed up
                busy = n.ssid; error = ""; triedPassword = password !== ""
                joinProc.command = password ? ["nmcli", "dev", "wifi", "connect", n.ssid, "password", password]
                                            : ["nmcli", "dev", "wifi", "connect", n.ssid]
                joinProc.running = true
            }

            PageTop { title: "Wi-Fi"; action: "refresh"; onActed: wp.scan(true) }
            Switch { label: Networking.wifiEnabled ? "On" : "Off"; on: Networking.wifiEnabled
                     onClicked: { Networking.wifiEnabled = !Networking.wifiEnabled; if (Networking.wifiEnabled) rescanSoon.start() } }
            Timer { id: rescanSoon; interval: 3000; onTriggered: wp.scan(true) }
            Text { visible: wp.error !== ""; text: wp.error; color: Theme.danger; font.family: Theme.font; font.pixelSize: 12 }
            Repeater {
                model: Networking.wifiEnabled ? wp.nets : []
                ColumnLayout {
                    id: netRow
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 6
                    ListRow {
                        icon: netRow.modelData.signal > 66 ? "network_wifi" : netRow.modelData.signal > 33 ? "network_wifi_2_bar" : "network_wifi_1_bar"
                        title: netRow.modelData.ssid
                        sub: netRow.modelData.use ? "Connected" : wp.busy === netRow.modelData.ssid ? "Joining…" : (netRow.modelData.secure ? "Secured" : "Open")
                        active: netRow.modelData.use
                        trail: netRow.modelData.secure ? "lock" : ""
                        onClicked: if (!netRow.modelData.use) wp.join(netRow.modelData, "")
                    }
                    RowLayout {
                        visible: wp.askFor === netRow.modelData.ssid
                        Layout.fillWidth: true
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 40; radius: 20; color: Theme.layer2
                            TextInput {
                                id: pw
                                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password; color: Theme.text; font.family: Theme.font; font.pixelSize: 14
                                focus: visible
                                Keys.onReturnPressed: wp.join(netRow.modelData, text)
                                Text { visible: !pw.text; anchors.verticalCenter: parent.verticalCenter; text: "Password"
                                       color: Theme.dim; font: pw.font }
                            }
                        }
                        TextBtn { text: "Join"; onClicked: wp.join(netRow.modelData, pw.text) }
                    }
                }
            }
            TextBtn { text: "Network settings"; onClicked: { run(["systemsettings", "kcm_networkmanagement"]); cc.open = false } }
        }
    }

    // ---------- Bluetooth: your devices; tap to connect or disconnect; search to add new ones
    Component { id: btPage
        ColumnLayout {
            id: bp
            spacing: 8
            readonly property var bt: Bluetooth.defaultAdapter
            readonly property var devs: Bluetooth.devices.values
                .filter(d => d.paired || d.connected || (bp.bt?.discovering ?? false))
                .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
            Component.onDestruction: if (bt?.discovering) bt.discovering = false
            function iconOf(d) {
                const i = d.icon ?? ""
                return /head|audio|card/.test(i) ? "headphones" : /mouse/.test(i) ? "mouse" : /keyboard/.test(i) ? "keyboard"
                     : /phone/.test(i) ? "smartphone" : /game|joystick/.test(i) ? "sports_esports" : /computer/.test(i) ? "computer" : "bluetooth"
            }
            PageTop {
                title: "Bluetooth"
                action: (bp.bt?.discovering ?? false) ? "stop" : "search"; actionOn: bp.bt?.discovering ?? false
                actionEnabled: bp.bt?.enabled ?? false; onActed: bp.bt.discovering = !bp.bt.discovering
            }
            Switch { label: (bp.bt?.enabled ?? false) ? "On" : "Off"; on: bp.bt?.enabled ?? false
                     onClicked: if (bp.bt) bp.bt.enabled = !bp.bt.enabled }
            Text { visible: bp.bt?.discovering ?? false; text: "Searching… put your device in pairing mode"
                   color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
            Repeater {
                model: (bp.bt?.enabled ?? false) ? bp.devs : []
                ListRow {
                    id: dr
                    required property var modelData
                    icon: bp.iconOf(modelData)
                    title: modelData.name || modelData.address
                    sub: modelData.connected ? "Connected" : modelData.pairing ? "Pairing…"
                       : modelData.paired ? "Not connected" : "Tap to pair"
                    active: modelData.connected
                    trail: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : ""
                    trailIsText: true
                    onClicked: {
                        const d = dr.modelData
                        if (d.connected) d.disconnect()
                        else if (d.paired) d.connect()
                        else { d.trusted = true; d.pair() }
                    }
                }
            }
            TextBtn { text: "Bluetooth settings"; onClicked: { run(["systemsettings", "kcm_bluetooth"]); cc.open = false } }
        }
    }

    // ---------- Hotspot: on/off, its name and password, how many devices joined
    Component { id: hotspotPage
        ColumnLayout {
            id: hp
            spacing: 8
            property string ssid: ""
            property string pass: ""
            property int clients: 0
            property bool reveal: false
            Process {
                id: hsInfo
                running: true
                command: [Quickshell.env("HOME") + "/.local/bin/sasy-hotspot", "info"]
                stdout: StdioCollector { onStreamFinished: {
                    const l = text.trim().split("\n")
                    hp.ssid = l[0] ?? ""; hp.pass = l[1] ?? ""; hp.clients = Number(l[2] ?? 0)
                } }
            }
            Timer { interval: 4000; running: cc.hotspot; repeat: true; onTriggered: hsInfo.running = true }
            Connections { target: cc; function onHotspotChanged() { hsInfo.running = true } }

            PageTop { title: "Hotspot" }
            Switch { label: cc.hotspotBusy ? "…" : cc.hotspot ? "On" : "Off"; on: cc.hotspot; onClicked: cc.toggleHotspot() }
            Text { visible: cc.hotspotMsg !== ""; text: cc.hotspotMsg; wrapMode: Text.WordWrap; Layout.fillWidth: true
                   color: Theme.danger; font.family: Theme.font; font.pixelSize: 12 }
            ListRow { visible: hp.ssid !== ""; icon: "wifi_tethering"; title: hp.ssid; sub: "Network name" }
            ListRow {
                visible: hp.pass !== ""
                icon: "key"; title: hp.reveal ? hp.pass : "••••••••••"; sub: hp.reveal ? "Password · tap to copy" : "Password · tap to show"
                onClicked: { if (hp.reveal) Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", hp.pass]); hp.reveal = true }
            }
            ListRow { visible: cc.hotspot; icon: "devices"; title: hp.clients === 1 ? "1 device joined" : hp.clients + " devices joined" }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: "You stay on your Wi-Fi while sharing it. The hotspot uses the same channel as your Wi-Fi."
                color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
            }
        }
    }

    // ---------- ASUS: performance, fans, battery limit, keyboard light, screen overdrive
    Component { id: asusPage
        ColumnLayout {
            id: ap
            spacing: 10
            property string profile: ""
            property int limit: 80
            property bool overdrive: false
            property bool cool: false
            property string effect: "Static"
            readonly property string coolCurve: "30c:20%,40c:30%,50c:45%,60c:60%,70c:75%,80c:90%,90c:100%,100c:100%"
            function refresh() { asusRead.running = true; asusProfileRead.running = true }
            Process {
                id: asusRead
                running: true
                command: ["sh", "-c", "asusctl profile get; asusctl battery info; echo OD; asusctl armoury get panel_overdrive; asusctl fan-curve --get-enabled"]
                stdout: StdioCollector { onStreamFinished: {
                    const t = text
                    const m = t.match(/Active profile: (\w+)/); if (m) ap.profile = m[1]
                    const b = t.match(/charge limit: (\d+)/); if (b) ap.limit = Number(b[1])
                    const od = t.split("OD")[1] ?? ""; ap.overdrive = /\(1\)/.test(od.split("\n").slice(0, 3).join(" "))
                    ap.cool = /CPU: enabled: true/.test(t)
                } }
            }
            function asus(args) { run(["asusctl"].concat(args), () => ap.refresh()) }
            function setCool(on) {
                const profiles = ["Quiet", "Balanced", "Performance"]
                const cmds = profiles.map(p => on
                    ? "asusctl fan-curve --mod-profile " + p + " --fan cpu --data '" + coolCurve + "' && asusctl fan-curve --mod-profile " + p
                      + " --fan gpu --data '" + coolCurve + "' && asusctl fan-curve --mod-profile " + p + " --enable-fan-curves true"
                    : "asusctl fan-curve --mod-profile " + p + " --default")
                run(["sh", "-c", cmds.join("; ")], () => ap.refresh())
            }
            function light(effect, colour) {
                ap.effect = effect
                if (colour) cc.kbdColour = colour
                const c = cc.kbdColour
                if (effect === "Static") asus(["aura", "effect", "static", "-c", c])
                else if (effect === "Breathe") asus(["aura", "effect", "breathe", "--colour", c, "--colour2", "000000", "--speed", "med"])
                else if (effect === "Pulse") asus(["aura", "effect", "pulse", "-c", c])
                else asus(["aura", "effect", "rainbow-cycle", "--speed", "med"])
            }
            component Label: Text { color: Theme.dim; font.family: Theme.font; font.pixelSize: 13; topPadding: 4 }

            PageTop { title: "ASUS" }
            Label { text: "Performance" }
            Segments { options: ["Quiet", "Balanced", "Performance"]; current: ap.profile; onPicked: v => ap.asus(["profile", "set", v]) }
            Label { text: "Fans" }
            Segments { options: ["Auto", "Max cooling"]; current: ap.cool ? "Max cooling" : "Auto"; onPicked: v => ap.setCool(v === "Max cooling") }
            Label { text: "Battery charge limit  ·  80% keeps the battery healthy when you are mostly plugged in" ; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Segments { options: ["60%", "80%", "100%"]; current: ap.limit + "%"; onPicked: v => ap.asus(["battery", "limit", String(parseInt(v))]) }
            TextBtn { text: "Charge to 100% once"; onClicked: ap.asus(["battery", "oneshot"]) }
            Label { text: "Keyboard light" }
            Segments { options: ["Static", "Breathe", "Pulse", "Rainbow"]; current: ap.effect; onPicked: v => ap.light(v, "") }
            Flow {
                Layout.fillWidth: true
                spacing: 10
                Repeater {
                    model: ["3d50c8", "7a83ff", "b07bff", "ff7aa6", "ff3b3b", "3fd0c2", "46dc8f", "ffffff"]
                    Rectangle {
                        id: sw
                        required property string modelData
                        width: 34; height: 34; radius: 17
                        color: "#" + modelData
                        border.width: cc.kbdColour === modelData ? 3 : 1
                        border.color: cc.kbdColour === modelData ? Theme.textLayer0 : Theme.glassEdge
                        scale: swMa.pressed ? 0.9 : 1
                        Behavior on scale { SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.003 } }
                        MouseArea { id: swMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: ap.light(ap.effect === "Rainbow" ? "Static" : ap.effect, sw.modelData) }
                    }
                }
            }
            Switch { label: "Screen overdrive (sharper motion)"; on: ap.overdrive
                     onClicked: ap.asus(["armoury", "set", "panel_overdrive", ap.overdrive ? "0" : "1"]) }
        }
    }

    // ---------- Night Light: on/off, how warm, and whether it only comes on at night
    Component { id: nightPage
        ColumnLayout {
            spacing: 10
            PageTop { title: "Night Light" }
            Switch { label: cc.night ? "On" : "Off"; on: cc.night; onClicked: cc.toggleNight() }
            Label { text: "Warmth  ·  further right is warmer and softer on the eyes" }
            Slider {
                id: warm
                icon: "thermostat"
                // 6000 K (barely warm) .. 2500 K (very warm)
                value: (6000 - cc.nightTemp) / 3500
                Timer { id: warmSet; interval: 120; onTriggered: cc.writeNight() }
                onMoved: v => { cc.nightTemp = Math.round((6000 - v * 3500) / 100) * 100; if (!cc.night) cc.night = true; warmSet.restart() }
            }
            Text { text: cc.nightTemp + " K"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 }
            Switch { label: "Only from sunset to sunrise"; on: cc.nightOnlyAtNight
                     onClicked: { cc.nightOnlyAtNight = !cc.nightOnlyAtNight; cc.writeNight() } }
            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12
                   text: "Night Light makes the screen warmer (less blue light). It changes smoothly over a few seconds." }
        }
    }

    // ---------- Sound: where sound goes, which microphone, and each app's volume
    Component { id: soundPage
        ColumnLayout {
            id: sp
            spacing: 8
            readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
            readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
            readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream)
            readonly property var apps: nodes.filter(n => n.isSink && n.isStream)
            PwObjectTracker { objects: sp.nodes }
            function nameOf(n) {
                if (/^alsa_output\.pci.*analog/.test(n.name)) return "Built-in speakers"
                if (/^alsa_input\.pci.*analog/.test(n.name)) return "Built-in microphone"
                return n.description || n.nickname || n.name
            }
            function iconOf(n) {
                const t = (nameOf(n) + " " + n.name).toLowerCase()
                return /hdmi|displayport/.test(t) ? "tv" : /bluez|blue/.test(t) ? "headphones"
                     : /headphone|headset/.test(t) ? "headphones" : /usb/.test(t) ? "usb" : "speaker"
            }

            PageTop { title: "Sound" }
            Text { text: "Output"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
            Repeater {
                model: sp.outputs
                ListRow {
                    required property var modelData
                    icon: sp.iconOf(modelData); title: sp.nameOf(modelData)
                    active: Pipewire.defaultAudioSink === modelData
                    sub: active ? "Playing here" : ""
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
            Text { text: "Input"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 13; topPadding: 6 }
            Repeater {
                model: sp.inputs
                ListRow {
                    required property var modelData
                    icon: "mic"; title: sp.nameOf(modelData)
                    active: Pipewire.defaultAudioSource === modelData
                    sub: active ? "In use" : ""
                    onClicked: Pipewire.preferredDefaultAudioSource = modelData
                }
            }
            Text { text: sp.apps.length ? "Apps" : "No app is playing sound"; color: Theme.dim; font.family: Theme.font
                   font.pixelSize: 13; topPadding: 6 }
            Repeater {
                model: sp.apps
                ColumnLayout {
                    id: app
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: app.modelData.properties["application.name"] ?? sp.nameOf(app.modelData)
                           color: Theme.text; font.family: Theme.font; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                    Slider {
                        icon: (app.modelData.audio?.muted ?? false) ? "volume_off" : "volume_up"
                        max: 1.5
                        value: app.modelData.audio?.volume ?? 0
                        onMoved: v => { app.modelData.audio.muted = false; app.modelData.audio.volume = v }
                        onIconClicked: app.modelData.audio.muted = !app.modelData.audio.muted
                    }
                }
            }
        }
    }

    // run a command; optional callback when it ends
    function run(cmd, done) {
        const p = runner.createObject(cc, { command: cmd })
        let finished = false
        const finish = () => { if (finished) return; finished = true; if (done) done(); p.destroy() }
        p.exited.connect(finish)
        // a command that is not installed never "exits": clean up when it stops running anyway
        p.runningChanged.connect(() => { if (!p.running) Qt.callLater(finish) })
        p.running = true
    }
    Component { id: runner; Process {} }
}
