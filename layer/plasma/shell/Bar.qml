pragma ComponentBehavior: Bound
// Sasy bar for Plasma: the same bar as Sasy OS (end-4 illogical-impulse, floating style).
// 40 px rounded bar inset 5 px, auto-hides like on Sasy (touch the top edge to show it).
// Left: Sasy button (Launchpad) + active window. Middle: workspaces + clock/tools/battery.
// Right: tray + status pill (opens the control centre).
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower

Scope {
    id: root
    required property var cc            // control centre (toggle)
    required property var launchpad
    property var calendar: null         // CalendarPop (clock click)

    // tooltips: one small label under the bar, shown after a short rest on a button
    property string tip: ""
    property real tipX: 0
    property string tipWant: ""
    Timer { id: tipWait; interval: 550; onTriggered: root.tip = root.tipWant }
    function hoverTip(text, item, on) {
        if (on && text) { tipWant = text; tipX = item.mapToItem(null, item.width / 2, 0).x; if (tip !== "") tip = text; else tipWait.restart() }
        else if (!on && tipWant === text) { tipWait.stop(); tipWant = ""; tip = "" }
    }
    // volume by a step (5% per wheel notch, finer on a touchpad), up to 150%; the island shows the level
    function volumeBy(step) {
        const a = Pipewire.defaultAudioSink?.audio; if (!a) return
        a.muted = false; a.volume = Math.max(0, Math.min(1.5, a.volume + step))
    }
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    Process {
        id: briStep
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(","); if (f.length >= 5) Events.level("bri", Number(f[2]) / Number(f[4]))
        } }
    }
    function overview() { run(["gdbus", "call", "--session", "-d", "org.kde.kglobalaccel", "-o", "/component/kwin",
                               "-m", "org.kde.kglobalaccel.Component.invokeShortcut", "Overview"]) }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            color: "transparent"
            // Default (his choice, 9 Dec, after trying windows that move out of the way: "keep the bar as it was"):
            // the bar floats over windows and hides by itself; no window is ever moved or resized for it.
            // Only the opt-in "Always shown" bar (Theme.barFixed) keeps its own space.
            exclusionMode: Theme.barFixed ? ExclusionMode.Normal : ExclusionMode.Ignore
            exclusiveZone: Theme.barFixed && !Bridge.fullscreen ? Theme.barHeight + 2 * Theme.barInset : 0
            onExclusiveZoneChanged: if (exclusiveZone > 0) fitLater.restart()
            Timer { id: fitLater; interval: 400; onTriggered: Bridge.fitAll() }
            WlrLayershell.namespace: "sasy-bar"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors { top: true; left: true; right: true }
            implicitHeight: Theme.barHeight + 2 * Theme.barInset + 44   // room for the shadow and the tooltips

            // Sasy auto-hide: show on the top edge, while hovered, on an empty workspace, or when the
            // control centre is open; hide for fullscreen apps
            // stays shown while the pointer is on it, and 0.8 s after it leaves (so it never hides mid-use)
            property bool hovered: false
            readonly property bool pointerIn: edge.hovered || zone.hovered || barHover.hovered
            onPointerInChanged: { if (pointerIn) { hideTimer.stop(); hovered = true } else hideTimer.restart() }
            Timer { id: hideTimer; interval: 800; onTriggered: win.hovered = false }
            // while a screenshot is taken, keep whatever it was (shown or hidden)
            property bool held: false
            Connections { target: Theme; function onCapturingChanged() { if (Theme.capturing) win.held = win.live } }
            readonly property bool shown: Theme.capturing ? held : live
            readonly property bool live: !Bridge.fullscreen && (Theme.barFixed || hovered || Bridge.empty || root.cc.open || root.launchpad.open || (root.calendar?.open ?? false))
            onShownChanged: Theme.barShown = shown
            mask: Region { item: win.shown ? hitZone : edgeStrip }
            // real blur behind the glass bar (KWin's blur effect)
            // only while shown: the blur area does not slide with the bar, so it must go when the bar hides
            BackgroundEffect.blurRegion: Region { item: win.shown ? bar : null; radius: bar.radius }

            Item { id: edgeStrip; width: parent.width; height: 3
                   HoverHandler { id: edge } }
            // the bar plus its 5 px margin: the whole strip counts as "on the bar"
            Item { id: hitZone; width: parent.width; height: Theme.barHeight + 2 * Theme.barInset
                   HoverHandler { id: zone } }

            Item {
                id: slide
                width: parent.width; height: parent.height
                y: win.shown ? 0 : -(Theme.barHeight + 2 * Theme.barInset)
                Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveFast } }

                Rectangle {   // tooltip
                    visible: opacity > 0
                    opacity: root.tip !== "" && win.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    x: Math.max(8, Math.min(parent.width - width - 8, root.tipX - width / 2))
                    y: Theme.barHeight + 2 * Theme.barInset + 2
                    width: tipLabel.implicitWidth + 18; height: 26; radius: 13
                    color: Theme.glassStrong; border.width: 1; border.color: Theme.glassEdge
                    Text { id: tipLabel; anchors.centerIn: parent; text: root.tip; color: Theme.textLayer0
                           font.family: Theme.font; font.pixelSize: Theme.fsSmaller }
                }
                RectangularShadow {
                    anchors.fill: bar
                    radius: bar.radius; blur: 9; offset.y: 1; spread: 1
                    color: Theme.shadow
                }
                Rectangle {
                    id: bar
                    HoverHandler { id: barHover }   // sees the mouse even while a button in the bar has it
                    x: Theme.barInset; y: Theme.barInset
                    width: parent.width - 2 * Theme.barInset
                    height: Theme.barHeight
                    radius: Theme.radiusWindow
                    color: Theme.glass
                    border.width: 1; border.color: Theme.glassEdge

                    // scroll anywhere on the bar: left half = screen brightness, right half = volume.
                    // (workspaces, tray icons and the status pill keep their own scroll)
                    MouseArea {
                        anchors.fill: parent; acceptedButtons: Qt.NoButton
                        property real acc: 0
                        onWheel: w => {
                            const d = w.angleDelta.y
                            if (w.x > width / 2) { root.volumeBy(d / 120 * 0.05); return }
                            acc += d                                             // brightness in 3% steps
                            if (Math.abs(acc) >= 60 && !briStep.running) {
                                briStep.command = ["sh", "-c", 'brightnessctl -q -n set "$1" && brightnessctl -m', "sh", acc > 0 ? "3%+" : "3%-"]
                                acc = 0; briStep.running = true
                            }
                        }
                    }

                    // ---------- left: Sasy button + active window
                    RowLayout {
                        anchors.left: parent.left; anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, wsGroup.x - 30)
                        spacing: 10
                        CircleButton {
                            implicitWidth: 30; implicitHeight: 30
                            tip: "Start  ·  right-click: power"
                            onClicked: Bridge.key("start")
                            onRightClicked: Bridge.key("power")
                            // the Sasy logo: his emblem (assets/sasy-emblem.png, kept out of git: it is third-party art);
                            // if that file is not there, the plain S mark
                            Image {
                                id: logo
                                anchors.centerIn: parent
                                readonly property bool emblem: status !== Image.Error && source.toString().endsWith("sasy-emblem.png")
                                width: emblem ? 26 : 19; height: width
                                source: Quickshell.shellDir + "/assets/sasy-emblem.png"
                                sourceSize: Qt.size(104, 104); smooth: true; mipmap: true
                                onStatusChanged: if (status === Image.Error)
                                    source = Quickshell.shellDir + (Theme.dark ? "/assets/sasy-logo-light.svg" : "/assets/sasy-logo-dark.svg")
                            }
                        }
                        ColumnLayout {
                            id: titleCol
                            Layout.fillWidth: true
                            spacing: -4
                            TapHandler { onTapped: root.overview() }
                            HoverHandler { cursorShape: Qt.PointingHandCursor
                                           onHoveredChanged: root.hoverTip("Show all windows", titleCol, hovered) }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: Bridge.app !== "" ? Bridge.app : "Desktop"
                                color: Theme.subtext; font.family: Theme.font; font.pixelSize: Theme.fsSmaller
                            }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: Bridge.title !== "" ? Bridge.title : ("Workspace " + Bridge.desktop)
                                color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: Theme.fsNormal
                            }
                        }
                    }

                    // ---------- middle: workspaces | Dynamic Island | clock group (the island sits in the gap)
                    property real gap: Theme.islandGap > 0 ? Theme.islandGap : 4
                    Behavior on gap { SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.3 } }
                    // island showing: it sits at the exact centre, groups on each side. Island hidden: the two
                    // groups are centred together as one block (they have different widths)
                    property real shift: Theme.islandGap > 0 ? 0 : (ckGroup.width - wsGroup.width) / 2
                    Behavior on shift { SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.3 } }
                    Group {
                        id: wsGroup
                        anchors.right: parent.horizontalCenter; anchors.rightMargin: bar.gap / 2 + bar.shift
                        anchors.verticalCenter: parent.verticalCenter
                        Workspaces {}
                    }
                    Group {
                        id: ckGroup
                        anchors.left: parent.horizontalCenter; anchors.leftMargin: bar.gap / 2 - bar.shift
                        anchors.verticalCenter: parent.verticalCenter
                            fixedWidth: 360
                            RowLayout {
                                spacing: 4
                                Clock {}
                                Item { implicitWidth: 6 }
                                UtilButton { icon: "screenshot_region"; tip: "Screenshot"; onClicked: run(["qs", "-c", "sasy-shell", "ipc", "call", "screenshot", "region"]) }
                                UtilButton { icon: "nightlight"; tip: root.cc.night ? "Night Light is on" : "Night Light"; active: root.cc.night; onClicked: root.cc.toggleNight() }
                                UtilButton { icon: "coffee"; tip: root.cc.caffeine ? "Caffeine: screen stays on" : "Caffeine (keep the screen on)"; active: root.cc.caffeine
                                             onClicked: { root.cc.caffeine = !root.cc.caffeine; Events.info("coffee", root.cc.caffeine ? "Caffeine on" : "Caffeine off", root.cc.caffeine ? "The screen stays awake" : "") } }
                                Battery {}
                            }
                    }

                    // ---------- right: tray + status pill
                    RowLayout {
                        anchors.right: parent.right; anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Repeater {
                            model: SystemTray.items
                            MouseArea {
                                id: tray
                                required property var modelData
                                implicitWidth: 26; implicitHeight: 26
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: e => {
                                    if (e.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate()
                                    else if (e.button === Qt.MiddleButton) modelData.secondaryActivate()
                                    else if (modelData.hasMenu) {
                                        const p = tray.mapToItem(null, 0, tray.height + 6)
                                        modelData.display(win, p.x, p.y)
                                    }
                                }
                                onWheel: w => modelData.scroll(w.angleDelta.y, false)
                                hoverEnabled: true
                                onContainsMouseChanged: root.hoverTip(modelData.tooltipTitle || modelData.title || modelData.id, tray, containsMouse)
                                IconImage { anchors.centerIn: parent; implicitSize: 20; source: tray.modelData.icon }
                            }
                        }
                        StatusPill {}
                    }
                }
            }
        }
    }

    // ---------- pieces
    component Group: Rectangle {
        property int fixedWidth: 0
        default property alias content: inner.data
        implicitHeight: 32
        implicitWidth: fixedWidth > 0 ? fixedWidth : inner.implicitWidth + 10
        radius: Theme.radiusSmall
        color: Theme.glassGroup
        Row { id: inner; x: Math.round((parent.width - width) / 2); anchors.verticalCenter: parent.verticalCenter }
    }

    // workspaces: dots, merged pills for used ones, app icons, sliding capsule for the current one
    component Workspaces: Item {
        id: ws
        readonly property int cell: 26
        readonly property int n: Math.max(1, Bridge.count)
        // all workspaces in use: a "+" at the end adds one more
        readonly property bool full: Array.from({ length: n }, (_, i) => Bridge.used[i] ?? false).every(u => u)
        implicitWidth: cell * (n + (full ? 1 : 0)); implicitHeight: cell
        Behavior on implicitWidth { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveMoveSmall } }
        function addDesktop() {
            Quickshell.execDetached(["qdbus6", "org.kde.KWin", "/VirtualDesktopManager", "createDesktop", String(n), ""])
            goNew.target = n + 1; goNew.restart()
        }
        Timer { id: goNew; interval: 250; property int target: 1; onTriggered: Bridge.goTo(target) }
        // right-click an empty extra workspace (6 and up) to remove it
        function removeDesktop(i) {
            Quickshell.execDetached(["sh", "-c",
                'id=$(gdbus call --session -d org.kde.KWin -o /VirtualDesktopManager -m org.freedesktop.DBus.Properties.Get '
                + 'org.kde.KWin.VirtualDesktopManager desktops | grep -o "[0-9a-f-]\\{36\\}" | sed -n "$1p"); '
                + '[ -n "$id" ] && qdbus6 org.kde.KWin /VirtualDesktopManager removeDesktop "$id"', "sh", String(i)])
        }
        function iconFor(d) {
            const w = Bridge.windows.find(x => x.desktop === d)
            if (!w) return ""
            const e = DesktopEntries.heuristicLookup(w.app) ?? DesktopEntries.heuristicLookup(w.cls)
            return e ? Quickshell.iconPath(e.icon, true) : ""
        }
        // used workspaces, joined into one pill where neighbours are used too
        Repeater {
            model: ws.n
            Rectangle {
                required property int index
                readonly property bool used: Bridge.used[index] ?? false
                readonly property bool usedLeft: index > 0 && (Bridge.used[index - 1] ?? false)
                readonly property bool usedRight: index < ws.n - 1 && (Bridge.used[index + 1] ?? false)
                visible: used
                x: index * ws.cell; width: ws.cell; height: ws.cell
                color: Theme.occupied
                topLeftRadius: usedLeft ? 0 : ws.cell / 2; bottomLeftRadius: topLeftRadius
                topRightRadius: usedRight ? 0 : ws.cell / 2; bottomRightRadius: topRightRadius
            }
        }
        // current workspace: a 22 px capsule that stretches as it slides (the Sasy "trail")
        Rectangle {
            id: cap
            readonly property real target: (Bridge.desktop - 1) * ws.cell + 2
            property real a: target
            property real b: target
            Behavior on a { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveMoveSmall } }
            Behavior on b { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveFast } }
            onTargetChanged: { a = target; b = target }
            x: Math.min(a, b); width: Math.abs(a - b) + 22
            y: 2; height: 22; radius: 11
            color: Theme.primary
        }
        Repeater {
            model: ws.n
            Item {
                id: cellItem
                required property int index
                x: index * ws.cell; width: ws.cell; height: ws.cell
                readonly property bool current: Bridge.desktop === index + 1
                readonly property string icon: ws.iconFor(index + 1)
                Rectangle {
                    visible: cellItem.icon === ""
                    anchors.centerIn: parent; width: 4.68; height: 4.68; radius: 2.34
                    color: cellItem.current ? Theme.textOnPrimary : (Bridge.used[cellItem.index] ? Theme.textOnSecondary : Theme.inactive)
                }
                IconImage {
                    visible: cellItem.icon !== ""
                    anchors.centerIn: parent; implicitSize: 18
                    source: cellItem.icon
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => {
                                if (e.button === Qt.LeftButton) Bridge.goTo(cellItem.index + 1)
                                else if (cellItem.index >= 5 && !(Bridge.used[cellItem.index] ?? false)) ws.removeDesktop(cellItem.index + 1)
                            } }
            }
        }
        // "+": add a workspace (only when every one is in use)
        Rectangle {
            x: ws.n * ws.cell + 2; y: 2; width: 22; height: 22; radius: 11
            visible: opacity > 0
            opacity: ws.full ? 1 : 0
            scale: ws.full ? (plusArea.pressed ? 0.85 : 1) : 0.5
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.3; epsilon: 0.005 } }
            color: plusArea.containsMouse ? Theme.layer2Hover : "transparent"
            border.width: 1; border.color: Theme.outlineVariant
            Text { anchors.centerIn: parent; text: "add"; font.family: Theme.icons; font.pixelSize: 16; color: Theme.textLayer1 }
            MouseArea { id: plusArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ws.addDesktop() }
        }
        MouseArea {   // scroll over the workspaces to move between them
            anchors.fill: parent; acceptedButtons: Qt.NoButton
            onWheel: w => Bridge.goTo(Math.max(1, Math.min(ws.n, Bridge.desktop + (w.angleDelta.y > 0 ? -1 : 1))))
        }
    }

    component Clock: Rectangle {
        id: ck
        implicitWidth: ckRow.implicitWidth + 16; implicitHeight: 26; radius: 13
        readonly property bool on: root.calendar?.open ?? false
        color: on ? Theme.secondaryContainer : (ckMa.containsMouse ? Theme.layer1Hover : "transparent")
        Behavior on color { ColorAnimation { duration: 150 } }
        SystemClock { id: clk; precision: SystemClock.Minutes }
        Row {
            id: ckRow
            anchors.centerIn: parent; spacing: 4
            Text { text: Qt.formatDateTime(clk.date, "hh:mm"); color: ck.on ? Theme.textOnSecondary : Theme.textLayer1
                   font.family: Theme.font; font.pixelSize: Theme.fsLarge; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "•"; color: ck.on ? Theme.textOnSecondary : Theme.textLayer1; font.family: Theme.font
                   font.pixelSize: Theme.fsNormal; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Qt.formatDateTime(clk.date, "ddd, dd/MM"); color: ck.on ? Theme.textOnSecondary : Theme.textLayer1
                   font.family: Theme.font; font.pixelSize: Theme.fsNormal; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: ckMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: root.hoverTip("Calendar", ck, containsMouse && !ck.on)
                    onClicked: { if (!root.calendar) return; root.tip = ""
                                 root.calendar.anchorX = ck.mapToItem(null, ck.width / 2, 0).x; root.calendar.open = !root.calendar.open } }
    }

    component UtilButton: CircleButton {
        property string icon: ""
        implicitWidth: 26; implicitHeight: 26
        Text { anchors.centerIn: parent; text: parent.icon; font.family: Theme.icons; font.pixelSize: 17
               color: parent.active ? Theme.textOnSecondary : Theme.textLayer0 }
    }

    component Battery: Item {
        readonly property var dev: UPower.displayDevice
        readonly property real pct: dev.percentage
        readonly property bool charging: dev.state === UPowerDeviceState.Charging
        // plugged in: also when the battery limit holds it ("pending charge", e.g. 83% with an 80% limit) or it is
        // full. Then it turns green with a bolt (before 9 Dec only real charging did, so a held battery looked unplugged)
        readonly property bool plugged: charging || dev.state === UPowerDeviceState.PendingCharge || dev.state === UPowerDeviceState.FullyCharged
        visible: dev.isLaptopBattery
        implicitWidth: plugged ? 42 : 30; implicitHeight: 18
        Behavior on implicitWidth { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        // the fill: on plugging in it sweeps up once from empty to the level; while really charging a soft shine runs
        property real fill: pct
        Behavior on fill { enabled: !plugSweep.running; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        onPluggedChanged: if (plugged) plugSweep.restart()
        NumberAnimation { id: plugSweep; target: bat; property: "fill"; from: 0; to: bat.pct; duration: 1100; easing.type: Easing.OutCubic
                          onFinished: bat.fill = Qt.binding(() => bat.pct) }
        id: bat
        Rectangle { anchors.fill: parent; radius: 9; color: Theme.batteryTrack }
        Rectangle {
            id: batFill
            width: parent.width * Math.max(0.08, parent.fill); height: parent.height; radius: 9
            color: parent.plugged ? Theme.green : (parent.pct <= 0.15 ? Theme.danger : Theme.textOnSecondary)
            Behavior on color { ColorAnimation { duration: 300 } }
            clip: true
            Rectangle {                                   // shine, only while really charging
                visible: bat.charging
                width: 10; height: parent.height; rotation: 18; color: "#66ffffff"
                NumberAnimation on x { running: bat.charging; from: -12; to: 46; duration: 1600; loops: Animation.Infinite }
            }
        }
        Row {
            anchors.centerIn: parent; spacing: 0
            Text { visible: bat.plugged; text: "bolt"; anchors.verticalCenter: parent.verticalCenter
                   color: Theme.layer0; font.family: Theme.icons; font.pixelSize: 12 }
            Text { text: Math.round(bat.pct * 100); anchors.verticalCenter: parent.verticalCenter
                   color: Theme.layer0; font.family: Theme.font; font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold }
        }
        function span(sec) { const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60); return (h ? h + " h " : "") + m + " min" }
        readonly property string tipText: Math.round(pct * 100) + "%  ·  "
            + (charging ? (dev.timeToFull > 0 ? "full in " + span(dev.timeToFull) : "charging")
               : dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge ? "plugged in, holding the limit"
               : dev.timeToEmpty > 0 ? span(dev.timeToEmpty) + " left" : "on battery")
        MouseArea { id: batMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: root.hoverTip(parent.tipText, parent, containsMouse)
                    onClicked: { root.tip = ""; root.cc.page = "asus"; root.cc.open = true } }
    }

    component StatusPill: Rectangle {
        id: sp
        readonly property var sink: Pipewire.defaultAudioSink
        readonly property var src: Pipewire.defaultAudioSource
        PwObjectTracker { objects: [sp.sink, sp.src].filter(x => x) }
        readonly property var wifiDev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
        readonly property bool wifiUp: (wifiDev?.networks?.values ?? []).some(n => n.connected)
        readonly property var btDev: Bluetooth.devices.values.find(d => d.connected) ?? null
        implicitHeight: 32; implicitWidth: row.implicitWidth + 20
        radius: 16
        color: root.cc.open ? Theme.secondaryContainer : (spm.containsMouse ? Theme.layer1Hover : "transparent")
        Behavior on color { ColorAnimation { duration: 150 } }
        readonly property color ic: root.cc.open ? Theme.textOnSecondary : Theme.textLayer0
        RowLayout {
            id: row
            anchors.centerIn: parent; spacing: 12
            Row {   // new notifications waiting in the control centre
                visible: Notifs.list.length > 0; spacing: 2
                Sym { name: "notifications"; color: sp.ic }
                Text { text: Notifs.list.length; color: sp.ic; font.family: Theme.font; font.pixelSize: Theme.fsSmaller
                       font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            }
            Sym { visible: root.cc.dnd; name: "do_not_disturb_on"; color: sp.ic }
            Sym { visible: root.cc.hotspot; name: "wifi_tethering"; color: sp.ic }
            Sym { visible: root.cc.fwMode === "public"; name: "shield"; color: sp.ic }
            Sym { visible: sp.src?.audio?.muted ?? false; name: "mic_off"; color: sp.ic }
            Sym { readonly property real v: sp.sink?.audio?.volume ?? 0
                  name: (sp.sink?.audio?.muted ?? false) || v < 0.01 ? "volume_off" : v < 0.5 ? "volume_down" : "volume_up"; color: sp.ic }
            Sym { name: !Networking.wifiEnabled ? "wifi_off" : sp.wifiUp ? "wifi" : "wifi_find"; color: sp.ic }
            Sym { name: !(Bluetooth.defaultAdapter?.enabled ?? false) ? "bluetooth_disabled" : sp.btDev ? "bluetooth_connected" : "bluetooth"; color: sp.ic }
        }
        MouseArea { id: spm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: root.hoverTip("Control centre", sp, containsMouse && !root.cc.open)
                    onClicked: { root.tip = ""; root.cc.open = !root.cc.open }
                    // scroll anywhere on the pill: volume in 5% steps (to 150%), the island shows the level
                    onWheel: w => root.volumeBy(w.angleDelta.y / 120 * 0.05) }
    }

    component Sym: Text { property string name: ""; text: name; font.family: Theme.icons; font.pixelSize: 19 }

    component CircleButton: Rectangle {
        id: cb
        property bool active: false
        property string tip: ""
        signal clicked()
        signal rightClicked()
        radius: width / 2
        color: active ? Theme.secondaryContainer : (cbm.containsMouse ? Theme.layer1Hover : "transparent")
        Behavior on color { ColorAnimation { duration: 150 } }
        MouseArea { id: cbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onContainsMouseChanged: root.hoverTip(cb.tip, cb, containsMouse)
                    onClicked: e => { root.tip = ""; e.button === Qt.RightButton ? cb.rightClicked() : cb.clicked() } }
    }

    function run(cmd) { Quickshell.execDetached(cmd) }
}
