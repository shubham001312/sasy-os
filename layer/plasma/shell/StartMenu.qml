pragma ComponentBehavior: Bound
// Sasy start menu: tap the Windows key. Spotlight-style search (apps, settings, Sasy actions, files, calculator,
// web; Top Hit with typed-ahead completion, learns what you open), your pinned apps, and
// "Recommended" (files you used lately). Your name at the bottom and the power button.
// Keys: type to search, Up / Down to pick, Enter to open, Esc or a click outside to close. Built only while open.
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: sm
    property bool open: false
    property var launchpad                       // for "All apps"
    IpcHandler { target: "start"; function toggle(): void { sm.open = !sm.open } }
    Connections { target: Bridge; function onKey(name) { if (name === "start") sm.open = !sm.open; else if (name === "dismiss") sm.open = false } }

    // pinned apps: the same list as the dock
    property var pinned: []
    FileView {
        path: Quickshell.env("HOME") + "/.config/sasy/dock.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { sm.pinned = JSON.parse(text()).pinnedApps ?? [] } catch (e) { sm.pinned = [] } }
    }
    // suggestions to fill the grid when few apps are pinned
    readonly property var extras: ["org.kde.dolphin", "systemsettings", "kitty", "chromium", "org.kde.kcalc",
                                   "code-oss", "org.kde.gwenview", "org.kde.okular", "org.kde.kate", "mpv"]
    function entryOf(id) { return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) }
    readonly property var shownPins: {
        const all = DesktopEntries.applications.values     // re-check when the app list (re)loads
        if (all.length === 0) return []
        const out = []
        for (const id of pinned.concat(extras)) {
            const e = entryOf(id)
            if (e && !out.some(x => x.id === e.id)) out.push(e)
            if (out.length >= 12) break
        }
        return out
    }

    // recent files (read when the menu opens)
    property var recent: []
    Process {
        id: recentProc
        command: ["python3", "-I", Quickshell.shellDir + "/bridge/recent.py", "6"]
        stdout: StdioCollector { onStreamFinished: { try { sm.recent = JSON.parse(text) } catch (e) { sm.recent = [] } } }
    }
    onOpenChanged: if (open) recentProc.running = true

    function when(t) {
        const d = new Date(t * 1000), now = new Date()
        if (d.toDateString() === now.toDateString()) return "Today, " + Qt.formatTime(d, "hh:mm")
        const y = new Date(now); y.setDate(now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "Yesterday"
        return Qt.formatDate(d, "d MMM")
    }
    function fileIcon(name) {
        const x = (name.split(".").pop() || "").toLowerCase()
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "heic"].includes(x)) return "image"
        if (["mp4", "mkv", "webm", "mov", "avi"].includes(x)) return "movie"
        if (["mp3", "flac", "ogg", "wav", "m4a"].includes(x)) return "music_note"
        if (x === "pdf") return "picture_as_pdf"
        if (["zip", "tar", "gz", "xz", "7z", "rar", "zst"].includes(x)) return "folder_zip"
        if (["py", "js", "ts", "qml", "sh", "c", "cpp", "rs", "go", "java", "json", "lua", "html", "css"].includes(x)) return "code"
        if (["doc", "docx", "odt", "txt", "md", "rtf"].includes(x)) return "description"
        if (["xls", "xlsx", "ods", "csv"].includes(x)) return "table"
        return "draft"
    }
    function openFile(p) { open = false; Qt.openUrlExternally(Bridge.fileUrl(p)) }

    // ---------- search data (Spotlight-style)
    // Plasma's settings pages, read once (bridge/settings.py)
    property var settingsList: []
    Process {
        running: true
        command: ["python3", "-I", Quickshell.shellDir + "/bridge/settings.py"]
        stdout: StdioCollector { onStreamFinished: { try { sm.settingsList = JSON.parse(text) } catch (e) {} } }
    }
    // what you open often ranks higher next time (like Spotlight learns)
    property var hist: ({})
    readonly property string histPath: Quickshell.env("HOME") + "/.config/sasy/search-history.json"
    FileView {
        path: sm.histPath; printErrors: false
        onLoaded: { try { sm.hist = JSON.parse(text()) } catch (e) { sm.hist = {} } }
    }
    function record(key) {
        const h = Object.assign({}, hist); h[key] = (h[key] || 0) + 1; hist = h
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")"; printf "%s\\n" "$2" > "$1"', "sh", histPath, JSON.stringify(h)])
    }
    function boost(key) { return Math.min(1.5, Math.log2((hist[key] || 0) + 1) * 0.5) }
    function ipc(args) { Quickshell.execDetached(["qs", "-c", "sasy-shell", "ipc", "call"].concat(args)) }
    // Sasy's own quick actions
    readonly property var actions: [
        { name: "Wi-Fi", kw: "wifi network internet wireless", sym: "wifi", run: () => ipc(["cc", "openPage", "wifi"]) },
        { name: "Bluetooth", kw: "bluetooth headphones earbuds devices pair", sym: "bluetooth", run: () => ipc(["cc", "openPage", "bluetooth"]) },
        { name: "Sound Output", kw: "sound volume speaker audio output headphones mic microphone", sym: "volume_up", run: () => ipc(["cc", "openPage", "sound"]) },
        { name: "Hotspot", kw: "hotspot tether share internet", sym: "wifi_tethering", run: () => ipc(["cc", "openPage", "hotspot"]) },
        { name: Theme.dark ? "Light Mode" : "Dark Mode", kw: "dark light mode theme appearance", sym: Theme.dark ? "light_mode" : "dark_mode",
          run: () => Events.themeToggle() },
        { name: "Night Light", kw: "night light warm eyes blue", sym: "nightlight", run: () => ipc(["cc", "toggleNight"]) },
        { name: "Screenshot", kw: "screenshot capture snip print", sym: "screenshot_region", run: () => ipc(["screenshot", "region"]) },
        { name: "Lock Screen", kw: "lock screen away", sym: "lock", run: () => Quickshell.execDetached(["loginctl", "lock-session"]) },
        { name: "Power Options", kw: "shut down shutdown restart reboot log out logout power off", sym: "power_settings_new", run: () => ipc(["power", "toggle"]) },
        { name: "Control Centre", kw: "quick settings control centre center panel", sym: "tune", run: () => ipc(["cc", "toggle"]) },
        { name: "Settings", kw: "settings preferences options configure sasy", sym: "settings", run: () => ipc(["settings", "launch"]) },
        { name: "Digital Wellbeing", kw: "screen time usage wellbeing hours apps", sym: "self_improvement", run: () => ipc(["settings", "open", "wellbeing"]) },
        { name: "Firewall & Privacy", kw: "firewall privacy home public network safety", sym: "shield", run: () => ipc(["settings", "open", "firewall"]) },
        { name: "Security", kw: "security virus scan lock encryption", sym: "verified_user", run: () => ipc(["settings", "open", "security"]) },
        { name: "Storage & Backup", kw: "storage disk space backup snapshots", sym: "hard_drive", run: () => ipc(["settings", "open", "storage"]) },
        { name: "Keyboard Shortcuts", kw: "keys shortcuts keyboard touchpad gestures", sym: "keyboard", run: () => ipc(["settings", "open", "input"]) },
        { name: "About This Laptop", kw: "about device hardware version", sym: "info", run: () => ipc(["settings", "open", "about"]) },
        { name: "App Store", kw: "app store install apps software discover flathub download", sym: "storefront",
          run: () => Bridge.run(["sh", "-c", "command -v plasma-discover >/dev/null && exec plasma-discover; exec kitty --hold -e \"$HOME/.local/bin/sasy-get\""]) },
        { name: "Check Hardware & Drivers", kw: "hardware drivers driver camera firmware bios update devices check", sym: "memory",
          run: () => Bridge.run(["kitty", "--hold", "-e", Quickshell.env("HOME") + "/.local/bin/sasy-hardware"]) },
        { name: "All Apps", kw: "launchpad all apps applications", sym: "apps", run: () => { if (sm.launchpad) sm.launchpad.open = true } }
    ]
    // files from Plasma's file index (Baloo), asked a moment after you stop typing
    property var files: []
    property string fileQuery: ""
    Timer { id: fileWait; interval: 180; onTriggered: { filesProc.command = ["baloosearch6", "-l", "6", sm.fileQuery]; filesProc.running = true } }
    Process {
        id: filesProc
        stdout: StdioCollector { onStreamFinished: {
            sm.files = text.split("\n").filter(l => l.startsWith("/")).map(p => ({ path: p, name: p.split("/").pop() }))
        } }
    }
    function findFiles(q) { files = []; fileQuery = q; if (q.length >= 2) fileWait.restart(); else fileWait.stop() }
    function launch(e) { open = false; Bridge.launch(e) }

    LazyLoader {
        active: sm.open
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-start"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            BackgroundEffect.blurRegion: Region { item: card; radius: card.radius }

            property real shown: 0
            Component.onCompleted: shown = 1
            Behavior on shown { SpringAnimation { spring: 4.5; damping: 0.42; epsilon: 0.003 } }

            // ---------- Spotlight-style search: a Top Hit, the rest of its name typed ahead, smart matching
            readonly property string q: search.text.trim()
            readonly property string ql: q.toLowerCase()
            onQChanged: { pick = 0; sm.findFiles(q) }
            readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)
            function words(t) { return t.replace(/([a-z])([A-Z])/g, "$1 $2").toLowerCase().split(/[\s\-_.&\/()]+/).filter(w => w) }
            // one wrong, missing or swapped letter (for words of 4+ letters)
            function near(a, b) {
                if (Math.abs(a.length - b.length) > 1) return false
                let i = 0, j = 0, edits = 0
                while (i < a.length && j < b.length) {
                    if (a[i] === b[j]) { i++; j++; continue }
                    if (++edits > 1) return false
                    if (a[i + 1] === b[j] && a[i] === b[j + 1]) { i += 2; j += 2; continue }   // swapped letters
                    if (a.length > b.length) i++; else if (b.length > a.length) j++; else { i++; j++ }
                }
                return edits + (a.length - i) + (b.length - j) <= 1
            }
            // lower is better; -1 = no match
            function match(name, extra) {
                const n = name.toLowerCase()
                if (n === ql) return 0
                if (n.startsWith(ql)) return 1
                const flat = n.replace(/[^a-z0-9 ]/g, "")                                    // "wi-fi" -> "wifi"
                if (flat.startsWith(ql)) return 1.2
                const ws = words(name)
                if (ws.some(w => w.startsWith(ql))) return 2
                if (ql.length >= 2 && ws.map(w => w[0]).join("").startsWith(ql)) return 2.5     // "vsc" -> VS Code
                if (n.includes(ql) || flat.split(" ").some(w => w.startsWith(ql))) return 3
                if (extra && (" " + extra.toLowerCase()).includes(" " + ql)) return 3.5      // a keyword starts with it
                if (ql.length >= 3) {                                                         // letters in order
                    let i = 0; for (const c of n) if (c === ql[i]) i++
                    if (i === ql.length) return 4
                }
                // small typo: compare with the start of each word, allowing one letter more, less or wrong
                if (ql.length >= 4 && ws.some(w => [ql.length - 1, ql.length, ql.length + 1].some(k => near(w.slice(0, k), ql)))) return 4.5
                if (extra && extra.toLowerCase().includes(ql)) return 5                     // inside a keyword
                return -1
            }
            readonly property string calc: {
                if (!/^[0-9+\-*/().%\s^]+$/.test(q) || !/[0-9]/.test(q) || !/[+\-*/%^]/.test(q)) return ""
                try {
                    const v = Function('"use strict"; return (' + q.replace(/\^/g, "**") + ')')()
                    return Number.isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : ""
                } catch (e) { return "" }
            }
            readonly property var found: {
                if (!q) return []
                const out = []
                const add = (it, sc) => { if (sc >= 0) { it.score = sc - sm.boost(it.key); out.push(it) } }
                for (const a of apps)
                    add({ kind: "app", key: "app:" + a.id, name: a.name, sub: a.genericName || a.comment || "Application",
                          icon: a.icon, run: () => Bridge.launch(a) },
                        match(a.name, (a.genericName ?? "") + " " + (a.keywords ?? []).join(" ") + " " + (a.comment ?? "")))
                for (const t of sm.settingsList)
                    add({ kind: "set", key: "set:" + t.id, name: t.name, sub: "Settings · " + t.desc, sym: t.sym ?? "settings",
                          run: () => Bridge.run(["systemsettings", t.id]) }, match(t.name, t.desc))
                for (const c of sm.actions)
                    add({ kind: "act", key: "act:" + c.name, name: c.name, sub: "Sasy", sym: c.sym, run: c.run }, match(c.name, c.kw))
                out.sort((x, y) => x.score - y.score || x.name.length - y.name.length)
                return out
            }
            readonly property var top: found.length ? found[0] : null
            // the rest of the Top Hit's name, typed ahead in grey (Tab or Right arrow takes it)
            readonly property string ghost: top && q.length && top.name.toLowerCase().startsWith(ql) ? top.name.slice(q.length) : ""
            // every row, in order: calculator, Top Hit, apps, settings, Sasy, files, web
            readonly property var rows: {
                if (!q) return []
                const r = []
                if (calc !== "") r.push({ kind: "calc", name: "= " + calc, sub: "Enter copies it", sym: "calculate", section: "Calculator",
                                          run: () => Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", calc]) })
                if (top) r.push(Object.assign({}, top, { section: "Top Hit", big: true }))
                const groups = [["app", "Applications", 5], ["set", "Settings", 4], ["act", "Sasy", 3]]
                for (const [k, title, max] of groups) {
                    const g = found.filter(x => x.kind === k && x !== top).slice(0, max)
                    g.forEach((x, i) => r.push(Object.assign({}, x, { section: i === 0 ? title : "" })))
                }
                sm.files.forEach((f, i) => r.push({ kind: "file", name: f.name, sub: f.path.replace(Quickshell.env("HOME"), "~"),
                    sym: sm.fileIcon(f.name), section: i === 0 ? "Files" : "", run: () => sm.openFile(f.path) }))
                r.push({ kind: "get", name: "Install “" + q + "”", sub: "Search every app store (Arch, Flathub, AUR)", sym: "download",
                         section: "", run: () => Bridge.run(["kitty", "--hold", "-e", Quickshell.env("HOME") + "/.local/bin/sasy-get", q]) })
                r.push({ kind: "web", name: "Search the web for “" + q + "”", sub: "Opens your browser", sym: "travel_explore",
                         section: "", run: () => Qt.openUrlExternally("https://www.google.com/search?q=" + encodeURIComponent(q)) })
                return r
            }
            property int pick: 0
            onRowsChanged: pick = Math.max(0, Math.min(pick, rows.length - 1))     // late file results keep your pick
            function runRow(r) {
                if (!r) return
                if (r.key) sm.record(r.key)
                sm.open = false
                r.run()
            }
            function enter() { runRow(rows[Math.min(pick, rows.length - 1)]) }
            function complete() { if (ghost !== "") { search.text = top.name; search.cursorPosition = search.text.length } }

            MouseArea { anchors.fill: parent; onClicked: sm.open = false }

            RectangularShadow {
                anchors.fill: card; radius: card.radius; blur: 30; offset.y: 8; color: "#66000000"
                opacity: card.opacity
            }
            Rectangle {
                id: card
                width: 640; height: 640
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - height - 110 + (1 - win.shown) * 30
                opacity: Math.min(1, win.shown * 1.3)
                radius: 26
                color: Theme.glassStrong
                border.width: 1; border.color: Theme.glassEdge
                MouseArea { anchors.fill: parent }        // clicks inside do not close it

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 16

                    // ---- search
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 46; radius: 23
                        color: Theme.layer1
                        border.width: 1; border.color: search.activeFocus ? Theme.primary : "transparent"
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                            Text { text: "search"; font.family: Theme.icons; font.pixelSize: 21; color: Theme.subtext }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                focus: true
                                color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 15
                                selectionColor: Theme.secondaryContainer
                                Text { visible: !search.text; anchors.verticalCenter: parent.verticalCenter
                                       text: "Search apps, settings and files"; color: Theme.subtext; font: search.font }
                                Row {   // typed-ahead completion, drawn right after what you typed
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: win.ghost !== "" && search.cursorPosition === search.text.length
                                    Text { text: search.text; color: "transparent"; font: search.font }
                                    Text { text: win.ghost; color: Theme.subtext; font: search.font }
                                }
                                Keys.onEscapePressed: search.text ? search.text = "" : sm.open = false
                                Keys.onReturnPressed: win.enter()
                                Keys.onEnterPressed: win.enter()
                                Keys.onDownPressed: win.pick = Math.min(win.pick + 1, Math.max(0, win.rows.length - 1))
                                Keys.onUpPressed: win.pick = Math.max(0, win.pick - 1)
                                Keys.onTabPressed: win.complete()
                                Keys.onRightPressed: e => { if (win.ghost !== "" && cursorPosition === text.length) win.complete(); else e.accepted = false }
                            }
                        }
                    }

                    // ---- results (while typing): sections like Spotlight, the Top Hit bigger
                    Flickable {
                        visible: win.q !== ""
                        Layout.fillWidth: true; Layout.fillHeight: true
                        contentHeight: resCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: resCol
                            width: parent.width
                            spacing: 2
                            Repeater {
                                model: win.rows
                                Column {
                                    id: rowWrap
                                    required property var modelData
                                    required property int index
                                    width: resCol.width
                                    spacing: 2
                                    Text {
                                        visible: rowWrap.modelData.section !== ""
                                        topPadding: rowWrap.index === 0 ? 0 : 8; bottomPadding: 2; leftPadding: 6
                                        text: rowWrap.modelData.section; color: Theme.subtext
                                        font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold
                                    }
                                    Rectangle {
                                        id: row
                                        readonly property bool big: rowWrap.modelData.big === true
                                        readonly property bool picked: win.pick === rowWrap.index
                                        width: parent.width; height: big ? 66 : 48; radius: 14
                                        color: picked ? (big ? Theme.secondaryContainer : Theme.layer1Hover) : (rma.containsMouse ? Theme.layer1 : "transparent")
                                        Behavior on color { ColorAnimation { duration: 90 } }
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 14
                                            Item {
                                                implicitWidth: row.big ? 42 : 30; implicitHeight: implicitWidth
                                                IconImage {
                                                    visible: rowWrap.modelData.kind === "app"
                                                    anchors.fill: parent
                                                    source: visible ? Quickshell.iconPath(rowWrap.modelData.icon, "application-x-executable") : ""
                                                }
                                                Rectangle {
                                                    visible: rowWrap.modelData.kind !== "app"
                                                    anchors.fill: parent; radius: width / 3.2
                                                    color: row.picked && row.big ? Theme.primary : Theme.secondaryContainer
                                                    Text { anchors.centerIn: parent; text: rowWrap.modelData.sym ?? ""; font.family: Theme.icons
                                                           font.pixelSize: parent.width * 0.58
                                                           color: row.picked && row.big ? Theme.textOnPrimary : Theme.textOnSecondary }
                                                }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 0
                                                Text { Layout.fillWidth: true; text: rowWrap.modelData.name; elide: Text.ElideRight
                                                       color: row.picked && row.big ? Theme.textOnSecondary : Theme.textLayer0
                                                       font.family: Theme.font; font.pixelSize: row.big ? 17 : 14
                                                       font.weight: row.big ? Font.DemiBold : Font.Normal }
                                                Text { Layout.fillWidth: true; visible: text !== ""; elide: Text.ElideMiddle
                                                       text: rowWrap.modelData.sub ?? ""
                                                       color: row.picked && row.big ? Theme.onSecondarySoft : Theme.subtext
                                                       font.family: Theme.font; font.pixelSize: 11 }
                                            }
                                            Text { visible: row.picked; text: "keyboard_return"; font.family: Theme.icons
                                                   font.pixelSize: 18; color: row.big ? Theme.textOnSecondary : Theme.subtext }
                                        }
                                        MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onEntered: win.pick = rowWrap.index; onClicked: win.runRow(rowWrap.modelData) }
                                    }
                                }
                            }
                        }
                    }

                    // ---- pinned
                    RowLayout {
                        visible: win.q === ""
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: "Pinned"; color: Theme.textLayer0
                               font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Rectangle {
                            implicitWidth: allRow.implicitWidth + 20; implicitHeight: 30; radius: 15
                            color: allMa.containsMouse ? Theme.layer1Hover : Theme.layer1
                            Row { id: allRow; anchors.centerIn: parent; spacing: 4
                                Text { text: "All apps"; color: Theme.textLayer1; font.family: Theme.font; font.pixelSize: 12
                                       anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "chevron_right"; font.family: Theme.icons; font.pixelSize: 16; color: Theme.textLayer1
                                       anchors.verticalCenter: parent.verticalCenter } }
                            MouseArea { id: allMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { sm.open = false; if (sm.launchpad) sm.launchpad.open = true } }
                        }
                    }
                    Grid {
                        visible: win.q === ""
                        Layout.fillWidth: true
                        columns: 6; rowSpacing: 6; columnSpacing: 4
                        Repeater {
                            model: sm.shownPins
                            Item {
                                id: tile
                                required property var modelData
                                width: 96; height: 88
                                Rectangle { anchors.fill: parent; radius: 16; color: tma.containsMouse ? Theme.layer1Hover : "transparent"
                                            Behavior on color { ColorAnimation { duration: 120 } } }
                                IconImage {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 10
                                    implicitSize: 42
                                    source: Quickshell.iconPath(tile.modelData.icon, "application-x-executable")
                                    scale: tma.pressed ? 0.9 : (tma.containsMouse ? 1.08 : 1)
                                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.003 } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 60
                                    width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                    text: tile.modelData.name; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 12
                                }
                                MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: sm.launch(tile.modelData) }
                            }
                        }
                    }

                    // ---- recommended: recent files
                    Text {
                        visible: win.q === ""
                        text: "Recommended"; color: Theme.textLayer0
                        font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold
                    }
                    GridLayout {
                        visible: win.q === ""
                        Layout.fillWidth: true; Layout.fillHeight: true
                        columns: 2; rowSpacing: 4; columnSpacing: 8
                        Repeater {
                            model: sm.recent
                            Rectangle {
                                id: rec
                                required property var modelData
                                Layout.fillWidth: true; Layout.alignment: Qt.AlignTop
                                implicitHeight: 54; radius: 14
                                color: recMa.containsMouse ? Theme.layer1Hover : "transparent"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 12
                                    Rectangle {
                                        implicitWidth: 36; implicitHeight: 36; radius: 10; color: Theme.secondaryContainer
                                        Text { anchors.centerIn: parent; text: sm.fileIcon(rec.modelData.name); font.family: Theme.icons
                                               font.pixelSize: 20; color: Theme.textOnSecondary }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text { Layout.fillWidth: true; text: rec.modelData.name; elide: Text.ElideMiddle
                                               color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13 }
                                        Text { text: sm.when(rec.modelData.time); color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11 }
                                    }
                                }
                                MouseArea { id: recMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: sm.openFile(rec.modelData.path) }
                            }
                        }
                        Text {
                            visible: sm.recent.length === 0
                            Layout.columnSpan: 2
                            text: "Files you open will show here."
                            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13
                        }
                        Item { Layout.fillHeight: true; Layout.columnSpan: 2 }
                    }

                    // ---- you, and the power button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Avatar { size: 36
                                 MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sm.open = false; Profile.change() } } }
                        Text { Layout.fillWidth: true; text: Profile.name; color: Theme.textLayer0
                               font.family: Theme.font; font.pixelSize: 14 }
                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: 20
                            color: pwMa.containsMouse ? Theme.layer1Hover : Theme.layer1
                            Text { anchors.centerIn: parent; text: "power_settings_new"; font.family: Theme.icons
                                   font.pixelSize: 20; color: Theme.textLayer0 }
                            MouseArea { id: pwMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { sm.open = false; Quickshell.execDetached(["qs", "-c", "sasy-shell", "ipc", "call", "power", "toggle"]) } }
                        }
                    }
                }
            }
        }
    }

    // your full name from the system (first part of the "comment" field), else the login name
    property string userName: Quickshell.env("USER")
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$USER" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: { const n = text.trim(); if (n) sm.userName = n } }
    }
}
