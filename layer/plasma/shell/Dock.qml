pragma ComponentBehavior: Bound
// Sasy dock for Plasma: the same dock as Sasy OS. Hidden until you touch the bottom edge (or the
// workspace is empty, or you pin it with the pin button). Pinned apps are shared with Sasy
// (~/.config/sasy/dock.json, pinnedApps). Click: open / bring back / minimise.
// Right-click: pin or unpin. Drag icons left/right to reorder, drag one up out of the dock to unpin it,
// drag apps from the Launchpad or a file manager onto the dock to pin them where you drop them.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: root
    required property var launchpad
    property bool pinnedOpen: false

    // ---- pinned apps (shared with Sasy)
    readonly property string cfgPath: Quickshell.env("HOME") + "/.config/sasy/dock.json"
    property var pinned: []
    FileView {
        id: cfg
        path: root.cfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.pinned = JSON.parse(text()).pinnedApps ?? [] } catch (e) { root.pinned = [] }
        }
    }
    function setPinned(list) {
        root.pinned = list
        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$(dirname "$1")"; printf "%s\\n" "$2" > "$1"',
            "sh", root.cfgPath, JSON.stringify({ pinnedApps: list }, null, 1)])
    }
    // ---- dragging inside the dock
    readonly property int step: 48              // one icon (45) + spacing (3)
    property int dragFrom: -1                   // index being dragged, -1 = none
    property int dragTo: -1
    property bool dragOut: false                // pulled up out of the dock: let go to unpin
    property int dropAt: -1                     // where an app from outside will land
    function finishDrag() {
        const from = dragFrom, to = dragTo, out = dragOut
        dragFrom = -1; dragTo = -1; dragOut = false
        if (from < 0) return
        const id = items[from].id
        if (out) { if (isPinned(id)) setPinned(pinned.filter(p => !same(p, id))); return }
        if (to === from) return
        const order = items.map(o => o.id)
        order.splice(to, 0, order.splice(from, 1)[0])
        setPinned(order.filter(x => same(x, id) || isPinned(x)))
    }
    function pinAt(id, at) {
        const order = items.map(o => o.id).filter(x => !same(x, id))
        order.splice(Math.max(0, Math.min(at, order.length)), 0, id)
        setPinned(order.filter(x => same(x, id) || isPinned(x)))
    }

    // ---- right-click menu and hover previews (one at a time)
    property string menuApp: ""
    property string previewApp: ""
    property real popX: 0                       // centre of the icon they belong to
    property var thumbs: ({})                   // window id -> picture
    Connections {
        target: Bridge
        function onThumbReady(id, path) { const t = Object.assign({}, root.thumbs); t[id] = path; root.thumbs = t }
    }
    function openPreview(id, x) {
        if (menuApp !== "" || dragFrom >= 0) return
        popX = x; previewApp = id
        for (const w of windowsOf(id)) if (!w.min) Bridge.thumb(w.id)
    }
    function openMenu(id, x) { previewApp = ""; popX = x; menuApp = id }
    function closePopups() { menuApp = ""; previewApp = "" }

    function same(a, b) { return a.toLowerCase() === b.toLowerCase() }
    function isPinned(id) { return root.pinned.some(p => same(p, id)) }
    function togglePin(id) { setPinned(isPinned(id) ? root.pinned.filter(p => !same(p, id)) : root.pinned.concat([id])) }

    // dock items: pinned apps first, then running apps that are not pinned
    property var items: []
    readonly property var wantedIds: {
        const out = root.pinned.slice()
        for (const w of Bridge.windows) {
            const id = w.app || w.cls
            if (id && !out.some(o => same(o, id))) out.push(id)
        }
        return out
    }
    // rebuilt only when the set of apps changes: a window title changing mid-drag must not destroy the icon you hold
    onWantedIdsChanged: {
        if (wantedIds.join("\n") === items.map(o => o.id).join("\n")) return
        dragFrom = -1; dragTo = -1; dragOut = false; dropAt = -1          // the list changed under a drag: cancel it cleanly
        items = wantedIds.map(id => ({ id: id }))
    }
    // for testing: which apps the dock shows, and the icon file each one gets
    IpcHandler {
        target: "dock"
        function items(): string {
            return root.items.map(o => o.id + " -> " + (Quickshell.iconPath(root.entryOf(o.id)?.icon ?? o.id, "application-x-executable")).split("/").pop()).join("\n")
        }
    }
    function windowsOf(id) { return Bridge.windows.filter(w => same(w.app, id) || same(w.cls, id)) }
    function entryOf(id) { return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) }

    function click(id) {
        const ws = windowsOf(id)
        if (ws.length === 0) { Bridge.launch(entryOf(id)); return }
        const a = ws.find(w => w.active)
        // Sasy: click the focused app to minimise it; click again to bring it back
        Bridge.toggle((a ?? ws.find(w => !w.min) ?? ws[0]).id)
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-dock"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors { bottom: true; left: true; right: true }
            implicitHeight: 57 + 20 + 40 + 260        // dock, gap, hover grow, and room for the menu / previews

            // stays shown while the pointer is on it, and 0.8 s after it leaves
            property bool hovered: false
            readonly property bool pointerIn: edge.hovered || zone.hovered || drop.containsDrag || root.dragFrom >= 0
                || popHover.hovered || dockHover.hovered
            onPointerInChanged: { if (pointerIn) { hideTimer.stop(); hovered = true } else hideTimer.restart() }
            Timer { id: hideTimer; interval: 800; onTriggered: { win.hovered = false; root.closePopups() } }
            // while a screenshot is taken, keep whatever it was (shown or hidden)
            property bool held: false
            Connections { target: Theme; function onCapturingChanged() { if (Theme.capturing) win.held = win.live } }
            readonly property bool shown: Theme.capturing ? held : live
            readonly property bool live: !Bridge.fullscreen
                && (root.pinnedOpen || hovered || Bridge.empty || Theme.appDragging)
            mask: Region { item: win.shown ? hitZone : edgeStrip; Region { item: pop.visible ? pop : null } }
            // real blur behind the glass (KWin's blur effect)
            BackgroundEffect.blurRegion: Region { item: win.shown ? dock : null; radius: dock.radius
                                                  Region { item: pop.visible ? pop : null; radius: 20 } }

            // only the bottom edge under the dock wakes it (not the whole bottom of the screen)
            Item { id: edgeStrip; anchors.bottom: parent.bottom; x: dock.x - 40; width: dock.width + 80; height: 3
                   HoverHandler { id: edge } }
            // the dock, its gap to the screen edge, and room above it for the hover grow and names
            Item {
                id: hitZone
                x: dock.x - 12; width: dock.width + 24
                anchors.bottom: parent.bottom; height: 57 + 20 + 40
                HoverHandler { id: zone }
            }

            Item {
                id: slide
                width: parent.width; height: parent.height
                y: win.shown ? 0 : 57 + 20 + 10
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveMove } }

                // ---- the pop-up card: right-click menu or window previews
                RectangularShadow { anchors.fill: pop; radius: pop.radius; blur: 18; offset.y: 4; color: "#66000000"
                                    visible: pop.visible; opacity: pop.opacity; scale: pop.scale }
                Rectangle {
                    id: pop
                    readonly property bool isMenu: root.menuApp !== ""
                    readonly property string app: isMenu ? root.menuApp : root.previewApp
                    readonly property bool want: app !== "" && win.shown && (isMenu || root.windowsOf(app).length > 0)
                    property real shownF: want ? 1 : 0
                    Behavior on shownF { SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.004 } }
                    visible: shownF > 0.02
                    opacity: Math.min(1, shownF * 1.3)
                    scale: 0.9 + 0.1 * shownF
                    transformOrigin: Item.Bottom
                    width: (isMenu ? menuCol.implicitWidth : previewRow.implicitWidth) + 20
                    height: (isMenu ? menuCol.implicitHeight : previewRow.implicitHeight) + 20
                    x: Math.max(8, Math.min(slide.width - width - 8, root.popX - width / 2))
                    y: dock.y - height - 14
                    radius: 20
                    color: Theme.glassStrong
                    border.width: 1; border.color: Theme.glassEdge
                    HoverHandler { id: popHover }

                    // menu: the app's own actions, new window, pin, close
                    Column {
                        id: menuCol
                        visible: pop.isMenu
                        x: 10; y: 10
                        spacing: 2
                        readonly property var entry: root.menuApp ? root.entryOf(root.menuApp) : null
                        readonly property var wins: root.menuApp ? root.windowsOf(root.menuApp) : []
                        Row {   // app name
                            spacing: 10; leftPadding: 8; bottomPadding: 6; topPadding: 2
                            IconImage { implicitSize: 22; anchors.verticalCenter: parent.verticalCenter
                                        source: Quickshell.iconPath(menuCol.entry?.icon ?? root.menuApp, "application-x-executable") }
                            Text { text: menuCol.entry?.name ?? root.menuApp; color: Theme.textLayer0; font.family: Theme.font
                                   font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Repeater {
                            model: menuCol.entry?.actions ?? []
                            MenuItem { required property var modelData; icon: "bolt"; text: modelData.name
                                       onActivated: { if (modelData.command && modelData.command.length) Bridge.run(modelData.command); else modelData.execute() } }
                        }
                        MenuItem { icon: menuCol.wins.length ? "add" : "open_in_new"; text: menuCol.wins.length ? "New window" : "Open"
                                   onActivated: Bridge.launch(menuCol.entry) }
                        MenuItem { icon: root.isPinned(root.menuApp) ? "keep_off" : "keep"
                                   text: root.isPinned(root.menuApp) ? "Remove from dock" : "Keep in dock"
                                   onActivated: root.togglePin(root.menuApp) }
                        MenuItem { visible: menuCol.wins.length > 0; icon: "close"; danger: true
                                   text: menuCol.wins.length > 1 ? "Close " + menuCol.wins.length + " windows" : "Close window"
                                   onActivated: menuCol.wins.forEach(w => Bridge.close(w.id)) }
                    }

                    // previews: one card per open window; click to go there
                    Row {
                        id: previewRow
                        visible: !pop.isMenu
                        x: 10; y: 10
                        spacing: 10
                        Repeater {
                            model: pop.isMenu ? [] : root.windowsOf(root.previewApp).slice(0, 5)
                            Item {
                                id: card
                                required property var modelData
                                readonly property string pic: root.thumbs[modelData.id] ?? ""
                                width: 200; height: 142
                                Rectangle {
                                    anchors.fill: parent; radius: 14
                                    color: cardMa.containsMouse ? Theme.layer1Hover : "transparent"
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                                ClippingRectangle {
                                    x: 6; y: 6; width: 188; height: 106; radius: 10
                                    color: Theme.layer1
                                    Image { anchors.fill: parent; source: card.pic ? "file://" + card.pic : ""; cache: false
                                            fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: !card.modelData.min
                                            opacity: status === Image.Ready ? 1 : 0
                                            Behavior on opacity { NumberAnimation { duration: 140 } } }
                                    IconImage {   // minimised or not captured yet: the app icon
                                        visible: card.modelData.min || card.pic === ""
                                        anchors.centerIn: parent; implicitSize: 40
                                        source: Quickshell.iconPath(root.entryOf(root.previewApp)?.icon ?? root.previewApp, "application-x-executable")
                                        opacity: 0.7
                                    }
                                }
                                Text {
                                    x: 10; y: 118; width: parent.width - 20
                                    text: card.modelData.title || (root.entryOf(root.previewApp)?.name ?? "")
                                    elide: Text.ElideRight; color: card.modelData.active ? Theme.textLayer0 : Theme.textLayer1
                                    font.family: Theme.font; font.pixelSize: 12
                                    font.weight: card.modelData.active ? Font.DemiBold : Font.Normal
                                }
                                MouseArea { id: cardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { Bridge.focus(card.modelData.id); root.closePopups() } }
                                Rectangle {   // close, only on hover
                                    x: parent.width - 30; y: 10; width: 22; height: 22; radius: 11
                                    visible: cardMa.containsMouse || closeMa.containsMouse
                                    color: closeMa.containsMouse ? Theme.danger : Theme.glassStrong
                                    Text { anchors.centerIn: parent; text: "close"; font.family: Theme.icons; font.pixelSize: 15
                                           color: closeMa.containsMouse ? Theme.onDanger : Theme.textLayer0 }
                                    MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: Bridge.close(card.modelData.id) }
                                }
                            }
                        }
                    }
                }

                RectangularShadow { anchors.fill: dock; radius: dock.radius; blur: 9; offset.y: 1; spread: 1; color: Theme.shadow }
                Rectangle {
                    id: dock
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 20
                    height: 57
                    width: row.implicitWidth + 10
                    radius: Theme.radiusLarge
                    color: drop.containsDrag ? Theme.glassStrong : Theme.glass
                    border.width: 1; border.color: drop.containsDrag ? Theme.primary : Theme.glassEdge
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveMove } }
                    // the dock contains the icons, so this sees the mouse even while an icon has it
                    HoverHandler { id: dockHover }

                    // drop an app here to pin it
                    DropArea {
                        id: drop
                        anchors.fill: parent
                        keys: ["text/uri-list"]
                        // the gap opens where the app will land
                        function at(x) {
                            const p = mapToItem(appsRow, x, 0)
                            return Math.max(0, Math.min(root.items.length, Math.round(p.x / root.step)))
                        }
                        onPositionChanged: d => root.dropAt = at(d.x)
                        onExited: root.dropAt = -1
                        onDropped: d => {
                            const where = at(d.x)
                            root.dropAt = -1
                            for (const u of d.urls) {
                                const m = String(u).match(/([^/:]+)\.desktop$/)
                                if (m) root.pinAt(m[1], where)
                            }
                            d.acceptProposedAction()
                        }
                    }

                    RowLayout {
                        id: row
                        anchors.centerIn: parent
                        spacing: 3
                        DockButton {
                            onClicked: root.pinnedOpen = !root.pinnedOpen
                            Text { anchors.centerIn: parent; text: "keep"; font.family: Theme.icons; font.pixelSize: 20
                                   color: root.pinnedOpen ? Theme.primary : Theme.textLayer0 }
                        }
                        Sep {}
                        Row {
                            id: appsRow
                            spacing: 3
                            Repeater {
                                model: root.items
                                AppButton {}
                            }
                            // room for an app dropped at the end
                            Item { width: root.dropAt >= root.items.length ? 24 : 0; height: 45
                                   Behavior on width { SpringAnimation { spring: 4.5; damping: 0.35; epsilon: 0.3 } } }
                        }
                        Sep {}
                        DockButton {
                            onClicked: root.launchpad.open = !root.launchpad.open
                            Text { anchors.centerIn: parent; text: "apps"; font.family: Theme.icons; font.pixelSize: 22
                                   color: Theme.textLayer0 }
                        }
                    }
                }
            }
        }
    }

    component Sep: Rectangle {
        implicitWidth: 1; implicitHeight: 57 - 32 - 27 + 23
        Layout.alignment: Qt.AlignVCenter
        color: Theme.outlineVariant
    }

    component DockButton: Rectangle {
        id: db
        signal clicked()
        implicitWidth: 45; implicitHeight: 45
        radius: Theme.radiusNormal
        color: dbm.containsMouse ? Theme.layer1Hover : "transparent"
        MouseArea { id: dbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: db.clicked() }
    }

    component MenuItem: Rectangle {
        id: mi
        property string icon: ""
        property string text: ""
        property bool danger: false
        signal activated()
        width: Math.max(200, mrow.implicitWidth + 24); height: visible ? 36 : 0
        radius: 10
        color: mma.containsMouse ? (danger ? Theme.dangerSoft : Theme.layer1Hover) : "transparent"
        Row {
            id: mrow
            x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 12
            Text { text: mi.icon; font.family: Theme.icons; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter
                   color: mi.danger ? Theme.danger : Theme.textLayer1 }
            Text { text: mi.text; font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter
                   color: mi.danger ? Theme.danger : Theme.textLayer0 }
        }
        MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { mi.activated(); root.closePopups() } }
    }

    component AppButton: Item {
        id: ab
        required property var modelData
        required property int index
        readonly property string appId: modelData.id
        readonly property bool dragged: root.dragFrom === index
        // others slide aside to show where the dragged icon will go
        readonly property real shift: {
            if (root.dragFrom >= 0 && !dragged && !root.dragOut) {
                if (root.dragFrom < index && index <= root.dragTo) return -root.step
                if (root.dragTo <= index && index < root.dragFrom) return root.step
            }
            if (root.dropAt >= 0 && index >= root.dropAt) return 24
            return 0
        }
        property real dx: 0
        property real dy: 0
        z: dragged ? 10 : 0
        transform: Translate {
            x: ab.dragged ? ab.dx : ab.shift
            y: ab.dragged ? Math.min(0, ab.dy) : 0
            Behavior on x { enabled: !ab.dragged; SpringAnimation { spring: 4.5; damping: 0.35; epsilon: 0.3 } }
            Behavior on y { enabled: !ab.dragged; SpringAnimation { spring: 4.5; damping: 0.35; epsilon: 0.3 } }
        }
        opacity: dragged && root.dragOut ? 0.45 : 1
        readonly property var entry: root.entryOf(appId)
        readonly property var wins: root.windowsOf(appId)
        readonly property bool active: wins.some(w => w.active)
        implicitWidth: 45; implicitHeight: 45

        Rectangle {
            anchors.fill: parent; radius: Theme.radiusNormal
            color: abm.containsMouse ? Theme.layer1Hover : "transparent"
        }
        IconImage {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            implicitSize: 35
            source: Quickshell.iconPath(ab.entry?.icon ?? ab.appId, "application-x-executable")
            // Sasy: the icon grows from its bottom edge on hover, with a spring
            transformOrigin: Item.Bottom
            scale: ab.dragged ? 1.15 : (abm.containsMouse && root.dragFrom < 0 ? 1.28 : 1)
            Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.3; epsilon: 0.002 } }
        }
        // running: small pills under the icon (dots when there are more than 3 windows)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 1
            spacing: 2
            Repeater {
                model: Math.min(ab.wins.length, 4)
                Rectangle {
                    width: ab.wins.length > 3 ? 4 : 10; height: 4; radius: 2
                    color: ab.active ? Theme.primary : Theme.runningDot
                }
            }
        }
        MouseArea {
            id: abm
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            // press and move: drag (reorder, or pull up to unpin)
            property point start
            property bool moved: false
            onPressed: e => { start = mapToItem(null, e.x, e.y); moved = false }
            onPositionChanged: e => {
                if (!pressed || e.buttons !== Qt.LeftButton) return
                const p = mapToItem(null, e.x, e.y)
                const ddx = p.x - start.x, ddy = p.y - start.y
                if (!moved && Math.hypot(ddx, ddy) < 8) return
                moved = true
                root.dragFrom = ab.index
                ab.dx = ddx; ab.dy = ddy
                root.dragOut = ddy < -70 && root.isPinned(ab.appId)
                root.dragTo = Math.max(0, Math.min(root.items.length - 1, ab.index + Math.round(ddx / root.step)))
            }
            onReleased: { if (moved) { root.finishDrag(); ab.dx = 0; ab.dy = 0 } }
            onCanceled: { root.dragFrom = -1; root.dragOut = false; ab.dx = 0; ab.dy = 0 }
            onClicked: e => {
                if (moved) return
                if (e.button === Qt.RightButton) root.openMenu(ab.appId, ab.centreX())
                else if (e.button === Qt.MiddleButton) Bridge.launch(ab.entry)     // new window
                else root.click(ab.appId)
            }
        }
        function centreX() { return ab.mapToItem(null, ab.width / 2, 0).x }
        // rest on an open app for a moment: show its windows
        Timer { id: previewWait; interval: 450
                onTriggered: if (abm.containsMouse && ab.wins.length > 0) root.openPreview(ab.appId, ab.centreX()) }
        Connections { target: abm; function onContainsMouseChanged() {
            if (abm.containsMouse) { previewWait.restart(); if (root.previewApp !== "" && root.previewApp !== ab.appId && ab.wins.length > 0) root.openPreview(ab.appId, ab.centreX()) }
            else previewWait.stop() } }
        // name tooltip above the icon (not while its menu or previews are open)
        Rectangle {
            visible: abm.containsMouse && root.menuApp === "" && root.previewApp !== ab.appId
                     && (root.dragFrom < 0 || (ab.dragged && root.dragOut))
            anchors.horizontalCenter: parent.horizontalCenter
            y: -34
            width: tip.implicitWidth + 16; height: 26; radius: 13
            color: Theme.layer2; border.width: 1; border.color: Theme.layer0Border
            Text { id: tip; anchors.centerIn: parent; text: ab.dragged && root.dragOut ? "Remove from dock" : (ab.entry?.name ?? ab.appId)
                   color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: Theme.fsSmall }
        }
    }
}
