pragma ComponentBehavior: Bound
// Sasy Settings: one clean window for everything. Sections on the left, each with its own coloured icon;
// the page on the right. Sasy's own controls (Wi-Fi, Hotspot, Night Light, ASUS, Firewall, Wellbeing...) live
// here, and every Plasma settings page is under "Advanced" with a proper icon.
// Open: start menu "Settings", the control centre's gear, or `qs -c sasy-shell ipc call settings open <section>`.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.UPower

Scope {
    id: st
    required property var cc                  // the control centre: shared state and its pages
    property bool open: false
    property string section: "wifi"
    property string filter: ""

    IpcHandler {
        target: "settings"
        function open(section: string): void { if (section) st.section = section; st.open = true }
        function launch(): void { st.open = true }      // not "show": qs treats that word as its own sub-command
        function close(): void { st.open = false }
    }

    readonly property var palette: ({
        slate: ["#6c7a9c", "#353f59"], night: ["#3a3f52", "#16181f"], sapphire: ["#4f8dff", "#1f47c9"],
        indigo: ["#7a83ff", "#3b3fb5"], violet: ["#b07bff", "#6236c9"], rose: ["#ff7aa6", "#c2366a"],
        coral: ["#ff8a6b", "#d2452c"], teal: ["#3fd0c2", "#14807a"], emerald: ["#46dc8f", "#1a9455"]
    })
    readonly property var sections: [
        { head: "Network" },
        { id: "wifi", name: "Wi-Fi", sym: "wifi", c: "sapphire", kw: "internet network wireless" },
        { id: "bluetooth", name: "Bluetooth", sym: "bluetooth", c: "sapphire", kw: "headphones devices pair" },
        { id: "hotspot", name: "Hotspot", sym: "wifi_tethering", c: "teal", kw: "share internet tether" },
        { id: "firewall", name: "Firewall & Privacy", sym: "shield", c: "emerald", kw: "network safety home public ports security" },
        { head: "Device" },
        { id: "sound", name: "Sound", sym: "volume_up", c: "rose", kw: "volume output input microphone speaker apps" },
        { id: "display", name: "Display & Night Light", sym: "monitor", c: "sapphire", kw: "brightness refresh rate 144 hz eye warm screen" },
        { id: "power", name: "Battery & Performance", sym: "bolt", c: "emerald", kw: "asus fans charge limit keyboard light profile" },
        { id: "input", name: "Keyboard & Touchpad", sym: "keyboard", c: "indigo", kw: "shortcuts keys mouse gestures scroll typing repeat hold" },
        { id: "storage", name: "Storage & Backup", sym: "hard_drive", c: "slate", kw: "disk space free snapshots files" },
        { head: "Personal" },
        { id: "look", name: "Appearance", sym: "palette", c: "violet", kw: "dark light mode theme wallpaper windows arrange tiling" },
        { id: "notif", name: "Notifications & Focus", sym: "notifications", c: "rose", kw: "do not disturb dnd alerts" },
        { id: "wellbeing", name: "Digital Wellbeing", sym: "self_improvement", c: "teal", kw: "screen time usage apps hours" },
        { id: "apps", name: "Apps", sym: "apps", c: "indigo", kw: "store install default autostart windows bottles" },
        { head: "System" },
        { id: "security", name: "Security", sym: "verified_user", c: "emerald", kw: "virus scan lock encryption rootkit updates" },
        { id: "about", name: "About", sym: "info", c: "slate", kw: "device hardware drivers version sasy" },
        { id: "advanced", name: "Advanced (all Plasma settings)", sym: "tune", c: "night", kw: "kde plasma system settings all" }
    ]
    readonly property var current: sections.find(s => s.id === section) ?? sections[1]

    // Plasma's pages, for "Advanced"
    property var kcms: []
    Process {
        running: true
        command: ["python3", "-I", Quickshell.shellDir + "/bridge/settings.py"]
        stdout: StdioCollector { onStreamFinished: { try { st.kcms = JSON.parse(text) } catch (e) {} } }
    }
    function kcm(id) { Bridge.run(["systemsettings", id]) }
    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    function term(args) { Bridge.run(["kitty", "--hold", "-e"].concat(args)) }
    function human(n) { const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; while (n >= 1024 && i < 4) { n /= 1024; i++ } return n.toFixed(i > 2 ? 1 : 0) + " " + u[i] }
    function span(sec) { const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60); return h ? h + " h " + m + " min" : m + " min" }

    // ---- facts read when the window opens
    property var facts: ({})
    Process {
        id: factsProc
        command: ["sh", "-c", 'echo "device=$(cat /sys/class/dmi/id/product_name 2>/dev/null)"; '
            + 'echo "cpu=$(grep -m1 "model name" /proc/cpuinfo | cut -d: -f2- | sed "s/^ //")"; '
            + 'echo "gpu=$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null | sed "s/, / · driver /")"; '
            + 'echo "ram=$(awk "/MemTotal/ {printf \\"%.0f GB\\", \\$2/1048576}" /proc/meminfo)"; '
            + 'echo "kernel=$(uname -r)"; echo "plasma=$(plasmashell --version 2>/dev/null | cut -d" " -f2)"; '
            + 'echo "root=$(df -B1 --output=size,used / | tail -1 | xargs)"; echo "home=$(df -B1 --output=size,used /home | tail -1 | xargs)"; '
            + 'echo "homeenc=$(findmnt -no SOURCE /home | grep -c mapper)"; '
            + 'echo "clam=$(stat -c %Y /var/lib/clamav/daily.c?d 2>/dev/null | sort -n | tail -1)"; '
            + '[ -r /var/lib/sasy/rkhunter.status ] && sed "s/^/rk_/" /var/lib/sasy/rkhunter.status; '
            + 'echo "snaps=$(snapper -c home list 2>/dev/null | grep -c "timeline\\|single")"; '
            + 'echo "lock=$(kreadconfig6 --file kscreenlockerrc --group Daemon --key Timeout)"; '
            + 'sasy-typing status 2>/dev/null | sed "s/^/typing_/"; echo "xkbsasy=$([ -f /etc/xkb/symbols/sasy ] && echo 1)"; '
            + 'echo "updates=$(command -v checkupdates >/dev/null && checkupdates 2>/dev/null | wc -l)"']
        stdout: StdioCollector { onStreamFinished: {
            const f = {}; for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) f[l.slice(0, i)] = l.slice(i + 1) }
            st.facts = f
            st.letters = f.typing_letters || "repeat"; st.keyWait = Number(f.typing_wait || 500)
        } }
    }
    // ---- typing: held letters (Mac way = they type once) and the wait before a held key repeats (sasy-typing)
    property string letters: "repeat"
    property int keyWait: 500
    function setLetters(v) { st.letters = v; Quickshell.execDetached(["sasy-typing", "letters", v]) }
    function setKeyWait(ms) { st.keyWait = ms; Quickshell.execDetached(["sasy-typing", "wait", String(ms)]) }
    // ---- screen time: today and the last 7 days (bridge.py writes one file per day)
    property var days: []                     // [{ day, total, apps: [[app, sec], ...] }], newest first
    Process {
        id: timeProc
        command: ["sh", "-c", 'cd "$HOME/.local/share/sasy/screentime" 2>/dev/null && for f in $(ls -1 *.json | sort -r | head -n 7); do printf "%s\\t" "${f%.json}"; cat "$f"; echo; done']
        stdout: StdioCollector { onStreamFinished: {
            const out = []
            for (const l of text.split("\n")) {
                const i = l.indexOf("\t"); if (i < 0) continue
                try {
                    const d = JSON.parse(l.slice(i + 1)); const apps = Object.entries(d).sort((a, b) => b[1] - a[1])
                    out.push({ day: l.slice(0, i), total: apps.reduce((t, a) => t + a[1], 0), apps: apps })
                } catch (e) {}
            }
            st.days = out
        } }
    }
    function appName(id) { const e = DesktopEntries.heuristicLookup(id); return e ? e.name : id }
    function appIcon(id) { const e = DesktopEntries.heuristicLookup(id); return Quickshell.iconPath(e ? e.icon : id, "application-x-executable") }
    onOpenChanged: if (open) { factsProc.running = true; timeProc.running = true; cc.readNight() }
    onSectionChanged: if (section === "wellbeing") timeProc.running = true

    LazyLoader {
        active: st.open
        FloatingWindow {
            id: win
            title: "Settings"
            implicitWidth: 1000; implicitHeight: 700
            minimumSize: Qt.size(760, 480)
            color: Theme.layer0
            onClosed: st.open = false

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ================= sidebar
                Rectangle {
                    Layout.fillHeight: true; implicitWidth: 268
                    color: Theme.layer1
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 14; spacing: 10
                        Text { text: "Settings"; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 22; font.weight: 500; leftPadding: 6 }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 19; color: Theme.layer2
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                                Text { text: "search"; font.family: Theme.icons; font.pixelSize: 18; color: Theme.subtext }
                                TextInput {
                                    id: find
                                    Layout.fillWidth: true; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13
                                    onTextChanged: st.filter = text.trim().toLowerCase()
                                    Text { visible: !find.text; text: "Search settings"; color: Theme.subtext; font: find.font
                                           anchors.verticalCenter: parent.verticalCenter }
                                }
                            }
                        }
                        Flickable {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            contentHeight: navCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                            Column {
                                id: navCol
                                width: parent.width; spacing: 2
                                Repeater {
                                    model: st.sections.filter(s => st.filter === "" ? true
                                        : !s.head && (s.name + " " + s.kw).toLowerCase().includes(st.filter))
                                    Item {
                                        id: nav
                                        required property var modelData
                                        readonly property bool head: modelData.head !== undefined
                                        readonly property bool on: !head && st.section === modelData.id
                                        width: navCol.width; height: head ? 30 : 42
                                        Text { visible: nav.head; text: nav.modelData.head ?? ""; x: 8; y: 12; color: Theme.subtext
                                               font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase }
                                        Rectangle {
                                            visible: !nav.head
                                            anchors.fill: parent; radius: 12
                                            color: nav.on ? Theme.secondaryContainer : (navMa.containsMouse ? Theme.layer1Hover : "transparent")
                                            Behavior on color { ColorAnimation { duration: 110 } }
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 12
                                                Tile { sym: nav.modelData.sym ?? ""; tint: nav.modelData.c ?? "slate"; size: 28 }
                                                Text { Layout.fillWidth: true; text: nav.modelData.name ?? ""; elide: Text.ElideRight
                                                       color: nav.on ? Theme.textOnSecondary : Theme.textLayer0
                                                       font.family: Theme.font; font.pixelSize: 14; font.weight: nav.on ? Font.DemiBold : Font.Normal }
                                            }
                                            MouseArea { id: navMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: st.section = nav.modelData.id }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ================= page
                Flickable {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: pageCol.implicitHeight + 56; clip: true; boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: pageCol
                        x: 32; y: 26; width: Math.min(parent.width - 64, 640)
                        spacing: 14
                        RowLayout {
                            spacing: 14
                            Tile { sym: st.current.sym; tint: st.current.c; size: 44 }
                            Text { text: st.current.name; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 26; font.weight: 400 }
                        }
                        Loader {
                            Layout.fillWidth: true
                            sourceComponent: ({
                                wifi: st.cc.pageFor("wifi"), bluetooth: st.cc.pageFor("bluetooth"), hotspot: st.cc.pageFor("hotspot"),
                                sound: st.cc.pageFor("sound"), power: st.cc.pageFor("asus"),
                                firewall: pFirewall, display: pDisplay, input: pInput, storage: pStorage, look: pLook, notif: pNotif,
                                wellbeing: pWellbeing, apps: pApps, security: pSecurity, about: pAbout, advanced: pAdvanced
                            })[st.section] ?? null
                        }
                    }
                }
            }
        }
    }

    // ================= pages
    Component { id: pFirewall
        ColumnLayout {
            spacing: 10
            Card {
                Row2 { title: st.cc.fwMode === "" ? "Firewall is not set up" : st.cc.fwMode === "home" ? "Home network (trusted)" : "Public network (protected)"
                       sub: st.cc.fwMode === "" ? "Run ./sasy-root.sh firewall" : (st.cc.fwNet || "No network")
                       sym: st.cc.fwMode === "home" ? "home" : "shield" }
                Pick { visible: st.cc.fwMode !== ""; options: ["Home", "Public"]; current: st.cc.fwMode === "home" ? "Home" : "Public"
                       onPicked: v => st.cc.setNetworkMode(v === "Home" ? "home" : "public") }
            }
            Note { text: "Everything going out always works. Coming in: always allowed are replies to your own connections, KDE Connect and your hotspot's phones. On Home networks, devices on the same network may also reach printers and casting, dev servers (ports 3000, 5173, 8000, 8080), Steam Remote Play and LAN games. On Public networks those are blocked. New networks start as Public." }
            Card {
                Row2 { title: "Ad and tracker blocking"; sub: "Sasy Ad Block list for every app"; sym: "block" }
                Row2 { title: "Open one more port (Home only)"; sub: "In a terminal: sudo sasy-firewall allow 4000"; sym: "lan" }
                Row2 { title: "Open everything for a while"; sub: "In a terminal: sudo sasy-firewall off-for 30   (minutes)"; sym: "timer" }
            }
        }
    }
    Component { id: pDisplay
        ColumnLayout {
            spacing: 10
            Loader { Layout.fillWidth: true; sourceComponent: st.cc.pageFor("night") }
            Card {
                Row2 { title: "Refresh rate"; sub: st.cc.hz > 60 ? "144 Hz · smooth" : "60 Hz · saves battery"; sym: "speed" }
                Pick { options: ["60 Hz", "144 Hz"]; current: st.cc.hz > 60 ? "144 Hz" : "60 Hz"; onPicked: v => { if ((v === "144 Hz") !== (st.cc.hz > 60)) st.cc.toggleHz() } }
            }
            Card {
                Link { title: "Resolution, scale and more screens"; sym: "monitor"; onClicked: st.kcm("kcm_kscreen") }
                Link { title: "Wallpaper"; sym: "wallpaper"; onClicked: st.kcm("kcm_wallpaper") }
            }
            Note { text: "Brightness: scroll on the left half of the bar, use the keys, or the slider in the control centre." }
        }
    }
    Component { id: pInput
        ColumnLayout {
            spacing: 10
            Text { text: "Typing"; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            Card {
                Toggle2 { title: "Repeat letters when held"
                          sub: st.letters === "repeat" ? "On: holding a letter types it again and again (ssss)."
                                                       : "Off: holding a letter types it once, like a Mac. Backspace, arrows and Space still repeat."
                          on: st.letters === "repeat"; onClicked: st.setLetters(st.letters === "repeat" ? "norepeat" : "repeat") }
                Row2 { title: "Wait before a held key repeats"; sub: (st.keyWait / 1000).toFixed(1) + " s"; sym: "timer" }
                Pick { options: ["Short", "Normal", "Long"]
                       current: st.keyWait <= 350 ? "Short" : st.keyWait >= 700 ? "Long" : "Normal"
                       onPicked: v => st.setKeyWait(v === "Short" ? 300 : v === "Long" ? 800 : 500) }
                Rectangle {
                    Layout.fillWidth: true; Layout.margins: 4; implicitHeight: 40; radius: 12; color: Theme.layer2
                    TextInput {
                        id: tryIt
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13
                        Text { visible: !tryIt.text && !tryIt.activeFocus; text: "Try it here: hold a key"; color: Theme.subtext; font: tryIt.font
                               anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
            Note { visible: st.facts.xkbsasy !== undefined && st.facts.xkbsasy !== "1"
                   text: "Letters still repeat until one step with your password is done: ./sasy-root.sh keyboard" }
            Text { text: "Sasy keys"; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            Card {
                Repeater {
                    model: [["Windows key", "Start menu and search"], ["Super + Space", "All apps (Launchpad)"], ["Super + N", "Control centre"],
                            ["Super + Enter", "Terminal"], ["Super + E", "Files"], ["Super + 1 … 9", "Go to workspace"],
                            ["PrtSc  /  Super + Shift + S", "Screenshot of an area"], ["Alt + PrtSc", "Screenshot of the whole screen"],
                            ["Alt + Tab", "Switch windows"], ["Alt + F4", "Close window; on the desktop: power menu"],
                            ["Pause", "Play / pause music"], ["Super + W", "Overview of all windows"]]
                    RowLayout {
                        id: keyRow
                        required property var modelData
                        Layout.fillWidth: true; Layout.margins: 4; spacing: 12
                        Rectangle { implicitWidth: keyText.implicitWidth + 18; implicitHeight: 26; radius: 8; color: Theme.layer3
                                    Text { id: keyText; anchors.centerIn: parent; text: keyRow.modelData[0]; color: Theme.textLayer0
                                           font.family: "JetBrains Mono"; font.pixelSize: 12 } }
                        Text { Layout.fillWidth: true; text: keyRow.modelData[1]; color: Theme.textLayer1; font.family: Theme.font; font.pixelSize: 13 }
                    }
                }
            }
            Note { text: "Touchpad: three fingers up shows all windows, three fingers down shows the desktop. Scroll on the bar: left half brightness, right half volume." }
            Card {
                Link { title: "Change shortcuts"; sym: "keyboard_command_key"; onClicked: st.kcm("kcm_keys") }
                Link { title: "Keyboard layout and typing"; sym: "keyboard"; onClicked: st.kcm("kcm_keyboard") }
                Link { title: "Touchpad"; sym: "touchpad_mouse"; onClicked: st.kcm("kcm_touchpad") }
                Link { title: "Mouse"; sym: "mouse"; onClicked: st.kcm("kcm_mouse") }
            }
        }
    }
    Component { id: pStorage
        ColumnLayout {
            spacing: 10
            Card {
                Usage { title: "Home (your files)"; sub: st.facts.homeenc === "1" ? "Encrypted" : ""; raw: st.facts.home ?? "" }
                Usage { title: "System"; sub: "Sasy and apps"; raw: st.facts.root ?? "" }
            }
            Card {
                Row2 { title: "Automatic backups"; sub: Number(st.facts.snaps ?? 0) > 0 ? st.facts.snaps + " snapshots of your home (hourly, daily, weekly)" : "Not set up: ./sasy-root.sh backup"; sym: "history" }
                Link { title: "Browse snapshots (restore a file)"; sym: "folder_open"; onClicked: st.sh('dolphin /home/.snapshots') }
                Link { title: "What fills the disk (Disk Usage)"; sym: "pie_chart"; onClicked: st.sh('command -v filelight >/dev/null && filelight "$HOME" || kitty --hold -e sh -c "du -h -d1 ~ | sort -h"') }
            }
            Note { text: "Snapshots protect against mistakes and bad updates, not against the disk failing. Copy important files to a USB drive or the cloud now and then." }
        }
    }
    Component { id: pLook
        ColumnLayout {
            spacing: 10
            Card {
                Row2 { title: "Mode"; sub: Theme.dark ? "Dark" : "Light"; sym: Theme.dark ? "dark_mode" : "light_mode" }
                Pick { options: ["Light", "Dark"]; current: Theme.dark ? "Dark" : "Light"; onPicked: v => { if ((v === "Dark") !== Theme.dark) Events.themeToggle() } }
            }
            Card {
                Toggle2 { title: "Auto-arrange windows"; sub: "Windows are tiled next to each other for you"; on: st.cc.tiling; onClicked: st.cc.toggleTiling() }
                Toggle2 { title: "Game Mode"; sub: "No animations, no blur, full power"; on: st.cc.game; onClicked: st.cc.toggleGame() }
            }
            Card {
                Row2 { title: "Top bar"; sub: Theme.barFixed ? "Always shown; windows fit under it" : "Hides by itself; comes back when you point at the top"; sym: "top_panel_open" }
                Pick { options: ["Always shown", "Hide automatically"]; current: Theme.barFixed ? "Always shown" : "Hide automatically"
                       onPicked: v => st.sh("mkdir -p ~/.config/sasy && echo " + (v === "Always shown" ? "fixed" : "auto") + " > ~/.config/sasy/bar") }
            }
            Card {
                Link { title: "Choose wallpaper picture"; sym: "image"; onClicked: st.kcm("kcm_wallpaper") }
                Link { title: "Fonts"; sym: "text_fields"; onClicked: st.kcm("kcm_fonts") }
                Link { title: "Cursor"; sym: "arrow_selector_tool"; onClicked: st.kcm("kcm_cursortheme") }
                Link { title: "Window borders and buttons"; sym: "web_asset"; onClicked: st.kcm("kcm_kwindecoration") }
            }
            Note { text: "Arrange the control centre with its pencil button. The dock: drag icons to reorder, drag one up to remove it." }
        }
    }
    Component { id: pNotif
        ColumnLayout {
            spacing: 10
            Card {
                Toggle2 { title: "Do Not Disturb"; sub: "No pop-ups in the island; they still go to the list. Urgent ones always show."
                          on: st.cc.dnd; onClicked: st.cc.dnd = !st.cc.dnd }
            }
            Card {
                Row2 { title: Notifs.list.length === 0 ? "No notifications" : Notifs.list.length + " in the list"; sub: "Newest first, in the control centre"; sym: "notifications" }
                Link { visible: Notifs.list.length > 0; title: "Clear all"; sym: "clear_all"; onClicked: Notifs.clearAll() }
            }
            Repeater {
                model: Notifs.list.slice(0, 8)
                Card {
                    id: nc
                    required property var modelData
                    Row2 { title: nc.modelData.summary || nc.modelData.appName; sub: nc.modelData.body ?? ""; sym: "chat_bubble" }
                }
            }
        }
    }
    Component { id: pWellbeing
        ColumnLayout {
            id: wb
            spacing: 10
            readonly property var today: st.days.find(d => d.day === Qt.formatDate(new Date(), "yyyy-MM-dd")) ?? { total: 0, apps: [] }
            readonly property real peak: Math.max(1, ...st.days.map(d => d.total))
            Card {
                ColumnLayout {
                    Layout.fillWidth: true; Layout.margins: 6; spacing: 2
                    Text { text: "Today"; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13 }
                    Text { text: wb.today.total > 0 ? st.span(wb.today.total) : "Just started counting"
                           color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 34; font.weight: 300 }
                }
                // last 7 days
                Row {
                    Layout.fillWidth: true; Layout.margins: 6; spacing: 10
                    Repeater {
                        model: st.days.slice().reverse()
                        Column {
                            id: bar
                            required property var modelData
                            spacing: 4
                            Item { width: 44; height: 80
                                   Rectangle { anchors.bottom: parent.bottom; width: parent.width; radius: 8
                                               height: Math.max(4, 80 * bar.modelData.total / wb.peak)
                                               color: bar.modelData.day === Qt.formatDate(new Date(), "yyyy-MM-dd") ? Theme.primary : Theme.secondaryContainer } }
                            Text { width: 44; horizontalAlignment: Text.AlignHCenter; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11
                                   text: Qt.formatDate(new Date(bar.modelData.day), "ddd") }
                        }
                    }
                }
            }
            Text { visible: wb.today.apps.length > 0; text: "Apps today"; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            Card {
                visible: wb.today.apps.length > 0
                Repeater {
                    model: wb.today.apps.slice(0, 10)
                    RowLayout {
                        id: ar
                        required property var modelData
                        Layout.fillWidth: true; Layout.margins: 4; spacing: 12
                        IconImage { implicitSize: 28; source: st.appIcon(ar.modelData[0]) }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            RowLayout {
                                Text { Layout.fillWidth: true; text: st.appName(ar.modelData[0]); elide: Text.ElideRight; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13 }
                                Text { text: st.span(ar.modelData[1]); color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 }
                            }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 5; radius: 3; color: Theme.layer3
                                        Rectangle { height: parent.height; radius: 3; color: Theme.primary
                                                    width: parent.width * ar.modelData[1] / Math.max(1, wb.today.apps[0][1]) } }
                        }
                    }
                }
            }
            Note { text: "Counted while the screen is unlocked, for the app in front. Kept only on this laptop (~/.local/share/sasy/screentime)." }
        }
    }
    Component { id: pApps
        ColumnLayout {
            spacing: 10
            Card {
                Link { title: "App Store"; sub: "Browse and install apps (Discover)"; sym: "storefront"; onClicked: st.sh("plasma-discover") }
                Link { title: "Install by name"; sub: "Searches Arch, Flathub and AUR (sasy-get)"; sym: "download"; onClicked: st.term([Quickshell.env("HOME") + "/.local/bin/sasy-get"]) }
                Link { title: "Windows apps"; sub: "Bottles: run .exe and .msi programs"; sym: "window"; onClicked: st.sh("flatpak run com.usebottles.bottles") }
            }
            Card {
                Link { title: "Default apps"; sub: "Browser, mail, file manager..."; sym: "apps"; onClicked: st.kcm("kcm_componentchooser") }
                Link { title: "Apps that start with the laptop"; sym: "rocket_launch"; onClicked: st.kcm("kcm_autostart") }
                Link { title: "App permissions (Flatpak)"; sym: "verified_user"; onClicked: st.kcm("kcm_app-permissions") }
                Link { title: "Which app opens which file"; sym: "file_open"; onClicked: st.kcm("kcm_filetypes") }
            }
        }
    }
    Component { id: pSecurity
        ColumnLayout {
            spacing: 10
            Card {
                Row2 { title: "Firewall"; sub: st.cc.fwMode === "" ? "Not set up" : st.cc.fwMode === "home" ? "On · Home network" : "On · Public network"; sym: "shield"; good: st.cc.fwMode !== "" }
                Row2 { title: "Home folder"; sub: st.facts.homeenc === "1" ? "Encrypted (password at start-up)" : "Not encrypted"; sym: "lock"; good: st.facts.homeenc === "1" }
                Row2 { title: "Screen lock"; sub: Number(st.facts.lock ?? 0) > 0 ? "Locks after " + st.facts.lock + " minutes idle" : "Does not lock by itself"; sym: "lock_clock"; good: Number(st.facts.lock ?? 0) > 0 }
                Row2 { title: "Virus scanner"; sub: st.facts.clam ? "Virus list from " + Qt.formatDateTime(new Date(Number(st.facts.clam) * 1000), "d MMM, hh:mm") + " · new downloads are scanned" : "Not set up: ./sasy-root.sh protect"
                       sym: "coronavirus"; good: !!st.facts.clam }
                Row2 { title: "Rootkit check"; sub: st.facts.rk_CHECKED ? "Last run " + st.facts.rk_CHECKED + " · " + (Number(st.facts.rk_NEW) > 0 ? st.facts.rk_NEW + " new warnings" : "nothing new") : "Not set up"
                       sym: "bug_report"; good: !!st.facts.rk_CHECKED && Number(st.facts.rk_NEW ?? 0) === 0 }
            }
            Card {
                Link { title: "Check for security updates now"; sym: "system_update_alt"; onClicked: st.term(["sh", "-c", "arch-audit -u || echo 'arch-audit is not installed'; echo; echo 'Update everything with: sudo pacman -Syu'"]) }
                Link { title: "Scan a folder for viruses"; sub: "Scans your Downloads now"; sym: "search_check"; onClicked: st.sh('"$HOME/.local/bin/sasy-scan" file "$HOME/Downloads"') }
                Link { title: "Lock screen settings"; sym: "lock"; onClicked: st.kcm("kcm_screenlocker") }
                Link { title: "Users and password"; sym: "group"; onClicked: st.kcm("kcm_users") }
            }
        }
    }
    Component { id: pAbout
        ColumnLayout {
            spacing: 10
            Card {                                   // you: the one profile picture of the whole system
                RowLayout {
                    Layout.fillWidth: true; Layout.margins: 8; spacing: 16
                    Avatar { size: 64 }
                    ColumnLayout { spacing: 0; Layout.fillWidth: true
                        Text { text: Profile.name; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 20; font.weight: 500 }
                        Text { text: "Your picture is used everywhere: login, lock screen, Sasy"; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13 } }
                }
                Link { title: "Change picture"; sym: "add_a_photo"; onClicked: Profile.change() }
            }
            Card {
                RowLayout {
                    Layout.fillWidth: true; Layout.margins: 8; spacing: 16
                    Image { source: Quickshell.shellDir + "/assets/sasy-emblem.png"; sourceSize: Qt.size(192, 192); width: 72; height: 72; smooth: true; mipmap: true
                            onStatusChanged: if (status === Image.Error) source = Quickshell.shellDir + (Theme.dark ? "/assets/sasy-logo-light.svg" : "/assets/sasy-logo-dark.svg") }
                    ColumnLayout { spacing: 0
                        Text { text: "Sasy"; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 26; font.weight: 500 }
                        Text { text: "on Arch Linux · KDE Plasma " + (st.facts.plasma ?? ""); color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13 } }
                }
            }
            Card {
                Row2 { title: st.facts.device || "Laptop"; sub: "Device"; sym: "laptop" }
                Row2 { title: st.facts.cpu || ""; sub: "Processor"; sym: "memory" }
                Row2 { title: st.facts.gpu || ""; sub: "Graphics"; sym: "developer_board" }
                Row2 { title: st.facts.ram || ""; sub: "Memory"; sym: "memory_alt" }
                Row2 { title: st.facts.kernel || ""; sub: "Linux kernel"; sym: "terminal" }
            }
            Card {
                Link { title: "Check hardware and drivers"; sub: "Also runs by itself every week"; sym: "fact_check"; onClicked: st.term([Quickshell.env("HOME") + "/.local/bin/sasy-hardware"]) }
                Link { title: "Update the system"; sub: "sudo pacman -Syu in a terminal"; sym: "system_update_alt"; onClicked: st.term(["sudo", "pacman", "-Syu"]) }
            }
        }
    }
    Component { id: pAdvanced
        ColumnLayout {
            spacing: 10
            Note { text: "Every Plasma settings page. Each opens in Plasma's own window." }
            GridLayout {
                Layout.fillWidth: true
                columns: 2; columnSpacing: 8; rowSpacing: 8
                Repeater {
                    model: st.kcms.filter(k => st.filter === "" || (k.name + " " + k.desc).toLowerCase().includes(st.filter))
                    Rectangle {
                        id: kc
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredWidth: 300
                        implicitHeight: 54; radius: 14
                        color: kcMa.containsMouse ? Theme.layer1Hover : Theme.layer1
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 12
                            Tile { sym: kc.modelData.sym; tint: kc.modelData.colour; size: 32 }
                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                Text { Layout.fillWidth: true; text: kc.modelData.name; elide: Text.ElideRight; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13 }
                                Text { Layout.fillWidth: true; text: kc.modelData.desc; elide: Text.ElideRight; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11 } }
                        }
                        MouseArea { id: kcMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: st.kcm(kc.modelData.id) }
                    }
                }
            }
        }
    }

    // ================= building blocks
    component Tile: Rectangle {            // a coloured icon tile, like Sasy's app icons
        property string sym: ""
        property string tint: "slate"
        property int size: 28
        implicitWidth: size; implicitHeight: size; radius: size * 0.29
        gradient: Gradient { GradientStop { position: 0; color: (st.palette[tint] ?? st.palette.slate)[0] }
                             GradientStop { position: 1; color: (st.palette[tint] ?? st.palette.slate)[1] } }
        Text { anchors.centerIn: parent; text: parent.sym; font.family: Theme.icons; font.pixelSize: parent.size * 0.6; color: "white" }
    }
    component Card: Rectangle {
        default property alias rows: cardCol.data
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + 16; radius: 18; color: Theme.layer1
        ColumnLayout { id: cardCol; x: 8; y: 8; width: parent.width - 16; spacing: 2 }
    }
    component Row2: RowLayout {
        property string title: ""
        property string sub: ""
        property string sym: ""
        property var good: undefined            // true: green tick, false: warning, undefined: nothing
        Layout.fillWidth: true; Layout.margins: 6; spacing: 14
        Text { visible: parent.sym !== ""; text: parent.sym; font.family: Theme.icons; font.pixelSize: 22; color: Theme.primary }
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Text { Layout.fillWidth: true; text: parent.parent.title; wrapMode: Text.WordWrap; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 14 }
            Text { Layout.fillWidth: true; visible: text !== ""; text: parent.parent.sub; wrapMode: Text.WordWrap; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 } }
        Text { visible: parent.good !== undefined; text: parent.good ? "check_circle" : "error"; font.family: Theme.icons; font.pixelSize: 20
               color: parent.good ? Theme.green : Theme.danger }
    }
    component Link: Rectangle {
        id: lk
        property string title: ""
        property string sub: ""
        property string sym: ""
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: sub ? 52 : 44; radius: 12
        color: lkMa.containsMouse ? Theme.layer1Hover : "transparent"
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 8; spacing: 14
            Text { text: lk.sym; font.family: Theme.icons; font.pixelSize: 22; color: Theme.primary }
            ColumnLayout { Layout.fillWidth: true; spacing: 0
                Text { Layout.fillWidth: true; text: lk.title; elide: Text.ElideRight; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 14 }
                Text { Layout.fillWidth: true; visible: lk.sub !== ""; text: lk.sub; elide: Text.ElideRight; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 } }
            Text { text: "chevron_right"; font.family: Theme.icons; font.pixelSize: 20; color: Theme.subtext }
        }
        MouseArea { id: lkMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lk.clicked() }
    }
    component Toggle2: RowLayout {
        id: tg
        property string title: ""
        property string sub: ""
        property bool on: false
        signal clicked()
        Layout.fillWidth: true; Layout.margins: 6; spacing: 14
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Text { Layout.fillWidth: true; text: tg.title; color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 14 }
            Text { Layout.fillWidth: true; visible: tg.sub !== ""; text: tg.sub; wrapMode: Text.WordWrap; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 } }
        Rectangle {
            implicitWidth: 46; implicitHeight: 26; radius: 13
            color: tg.on ? Theme.primary : Theme.layer3
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter
                        x: tg.on ? parent.width - width - 3 : 3; color: tg.on ? Theme.textOnPrimary : Theme.subtext
                        Behavior on x { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.3 } } }
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: tg.clicked() }
        }
    }
    component Pick: Rectangle {
        id: pk
        property var options: []
        property string current: ""
        signal picked(string value)
        Layout.fillWidth: true; Layout.margins: 4
        implicitHeight: 40; radius: 20; color: Theme.layer2
        Row {
            anchors.fill: parent; anchors.margins: 4; spacing: 4
            Repeater {
                model: pk.options
                Rectangle {
                    id: po
                    required property string modelData
                    readonly property bool on: pk.current === modelData
                    width: (parent.width - (pk.options.length - 1) * 4) / pk.options.length; height: parent.height; radius: height / 2
                    color: on ? Theme.primary : (poMa.containsMouse ? Theme.layer2Hover : "transparent")
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Text { anchors.centerIn: parent; text: po.modelData; color: po.on ? Theme.textOnPrimary : Theme.textLayer0; font.family: Theme.font; font.pixelSize: 13 }
                    MouseArea { id: poMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pk.picked(po.modelData) }
                }
            }
        }
    }
    component Usage: ColumnLayout {
        property string title: ""
        property string sub: ""
        property string raw: ""               // "size used" in bytes
        readonly property real size: Number(raw.split(" ")[0] || 0)
        readonly property real used: Number(raw.split(" ")[1] || 0)
        Layout.fillWidth: true; Layout.margins: 6; spacing: 6
        RowLayout {
            Text { Layout.fillWidth: true; text: parent.parent.title + (parent.parent.sub ? "  ·  " + parent.parent.sub : ""); color: Theme.textLayer0; font.family: Theme.font; font.pixelSize: 14 }
            Text { text: parent.parent.size > 0 ? st.human(parent.parent.size - parent.parent.used) + " free of " + st.human(parent.parent.size) : ""
                   color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 8; radius: 4; color: Theme.layer3
                    Rectangle { height: parent.height; radius: 4; width: parent.width * (parent.parent.size > 0 ? parent.parent.used / parent.parent.size : 0)
                                color: parent.parent.size > 0 && parent.parent.used / parent.parent.size > 0.9 ? Theme.danger : Theme.primary } }
    }
    component Note: Text {
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12; leftPadding: 4; rightPadding: 4
    }
}
