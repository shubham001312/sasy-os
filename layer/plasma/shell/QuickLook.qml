pragma ComponentBehavior: Bound
// Sasy Quick Look: preview a file without opening it (right-click > Quick Look in Files).
// Photos, the first page of PDFs, a frame of videos (Play opens it), the text of text/code files, and details
// for everything else. Enter opens it with its app, Esc or Space closes. Built only while open.
// IPC: qs -c sasy-shell ipc call quicklook open <path>
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: ql
    property string path: ""
    property bool open: false
    property string mime: ""
    property string info: ""                  // size · type · date
    property string picture: ""               // image to show (the file itself, or a rendered page/frame)
    property string text: ""
    readonly property string name: path.split("/").pop()
    readonly property string kind: mime.startsWith("image/") ? "image"
        : mime === "application/pdf" ? "pdf"
        : mime.startsWith("video/") ? "video"
        : (mime.startsWith("text/") || /json|xml|javascript|x-shellscript|x-python|toml|yaml/.test(mime)) ? "text"
        : "other"
    readonly property string tmp: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/sasy-quicklook.png"

    Connections { target: Bridge; function onKey(name) { if (name === "dismiss") ql.open = false } }
    IpcHandler {
        target: "quicklook"
        function open(p: string): void { ql.show(p) }
        function close(): void { ql.open = false }
    }

    function show(p) {
        path = p; mime = ""; info = ""; picture = ""; text = ""
        open = true
        probe.command = ["sh", "-c", 'file -b --mime-type -- "$1"; stat -c "%s %Y" -- "$1"', "sh", p]
        probe.running = true
    }
    function human(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i ? n.toFixed(1) : n) + " " + u[i]
    }
    Process {
        id: probe
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n")
            ql.mime = l[0] ?? ""
            const st = (l[1] ?? "").split(" ")
            ql.info = ql.human(Number(st[0] || 0)) + "  ·  " + (ql.mime.split("/")[1] ?? "") + "  ·  "
                      + Qt.formatDateTime(new Date(Number(st[1] || 0) * 1000), "d MMM yyyy, hh:mm")
            if (ql.kind === "image") ql.picture = Bridge.fileUrl(ql.path)
            else if (ql.kind === "pdf" || ql.kind === "video") {
                render.command = ql.kind === "pdf"
                    ? ["sh", "-c", 'rm -f "$2"; pdftoppm -png -r 110 -f 1 -l 1 -singlefile -- "$1" "${2%.png}" 2>/dev/null', "sh", ql.path, ql.tmp]
                    : ["sh", "-c", 'rm -f "$2"; ffmpeg -v error -y -ss 2 -i "$1" -frames:v 1 -vf scale=1280:-2 "$2" 2>/dev/null || ffmpeg -v error -y -i "$1" -frames:v 1 "$2"', "sh", ql.path, ql.tmp]
                render.running = true
            } else if (ql.kind === "text") { reader.command = ["head", "-c", "200000", "--", ql.path]; reader.running = true }
        } }
    }
    Process {
        id: render
        // a failed render shows the details view, not the previous file's picture
        onExited: code => ql.picture = code === 0 ? "file://" + ql.tmp + "?" + Date.now() : ""
    }
    Process {   // only the first 200 KB are read (a huge log must not freeze the shell); 400 lines, long lines cut
        id: reader
        stdout: StdioCollector { onStreamFinished: ql.text = text.split("\n").slice(0, 400).map(l => l.length > 600 ? l.slice(0, 600) + " …" : l).join("\n") }
    }
    function openWithApp() { open = false; Qt.openUrlExternally(Bridge.fileUrl(path)) }

    LazyLoader {
        active: ql.open
        PanelWindow {
            id: win
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "sasy-quicklook"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            BackgroundEffect.blurRegion: Region { item: card; radius: card.radius }

            property real shown: 0
            Component.onCompleted: shown = 1
            Behavior on shown { SpringAnimation { spring: 4.5; damping: 0.42; epsilon: 0.003 } }

            Rectangle { anchors.fill: parent; color: "#66000000"; opacity: win.shown
                        MouseArea { anchors.fill: parent; onClicked: ql.open = false } }

            Item {
                anchors.fill: parent; focus: true
                Keys.onEscapePressed: ql.open = false
                Keys.onSpacePressed: ql.open = false
                Keys.onReturnPressed: ql.openWithApp()
                Keys.onEnterPressed: ql.openWithApp()
            }

            RectangularShadow { anchors.fill: card; radius: card.radius; blur: 30; offset.y: 8; color: "#66000000"; opacity: card.opacity }
            Rectangle {
                id: card
                anchors.centerIn: parent
                width: Math.min(parent.width * 0.72, 1100); height: Math.min(parent.height * 0.82, 760)
                scale: 0.94 + 0.06 * win.shown; opacity: Math.min(1, win.shown * 1.3)
                radius: 24
                color: Theme.glassStrong
                border.width: 1; border.color: Theme.glassEdge
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 18
                    spacing: 14
                    // ---- header: icon, name, details, Open, close
                    RowLayout {
                        Layout.fillWidth: true; spacing: 12
                        IconImage { implicitSize: 36
                                    source: Quickshell.iconPath(ql.mime ? ql.mime.replace("/", "-") : "unknown", "unknown") }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Text { Layout.fillWidth: true; text: ql.name; elide: Text.ElideMiddle; color: Theme.textLayer0
                                   font.family: Theme.font; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Text { Layout.fillWidth: true; text: ql.info; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        Rectangle {
                            implicitWidth: openRow.implicitWidth + 28; implicitHeight: 36; radius: 18
                            color: openMa.containsMouse ? Qt.lighter(Theme.primary, 1.08) : Theme.primary
                            Row { id: openRow; anchors.centerIn: parent; spacing: 6
                                Text { text: ql.kind === "video" ? "play_arrow" : "open_in_new"; font.family: Theme.icons
                                       font.pixelSize: 18; color: Theme.textOnPrimary; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: ql.kind === "video" ? "Play" : "Open"; color: Theme.textOnPrimary
                                       font.family: Theme.font; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter } }
                            MouseArea { id: openMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: ql.openWithApp() }
                        }
                        Rectangle {
                            implicitWidth: 36; implicitHeight: 36; radius: 18
                            color: closeMa.containsMouse ? Theme.layer1Hover : "transparent"
                            Text { anchors.centerIn: parent; text: "close"; font.family: Theme.icons; font.pixelSize: 20; color: Theme.textLayer0 }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: ql.open = false }
                        }
                    }
                    // ---- the preview
                    ClippingRectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        radius: 16
                        color: Theme.layer1
                        Image {
                            visible: ql.picture !== ""
                            anchors.fill: parent; anchors.margins: 8
                            source: ql.picture; fillMode: Image.PreserveAspectFit
                            asynchronous: true; cache: false; smooth: true; mipmap: true
                            sourceSize.width: 2200; sourceSize.height: 2200
                        }
                        Flickable {
                            visible: ql.kind === "text"
                            anchors.fill: parent; anchors.margins: 14
                            contentWidth: width; contentHeight: textView.implicitHeight
                            clip: true; boundsBehavior: Flickable.StopAtBounds
                            Text { id: textView; width: parent.width; text: ql.text; wrapMode: Text.WrapAnywhere
                                   textFormat: Text.PlainText; color: Theme.textLayer0
                                   font.family: "JetBrains Mono"; font.pixelSize: 13 }
                        }
                        Column {   // anything else: a big icon and the details
                            visible: ql.kind === "other" || (ql.picture === "" && ql.kind !== "text")
                            readonly property bool failed: ql.kind !== "other" && ql.mime !== "" && !render.running
                            anchors.centerIn: parent; spacing: 14
                            IconImage { anchors.horizontalCenter: parent.horizontalCenter; implicitSize: 128
                                        source: Quickshell.iconPath(ql.mime ? ql.mime.replace("/", "-") : "unknown", "unknown") }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ql.kind === "other" ? ql.info : parent.failed ? "No preview for this file" : "Loading preview…"
                                   color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13 }
                        }
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; text: "Enter opens  ·  Esc or Space closes"
                           color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12 }
                }
            }
        }
    }
}
