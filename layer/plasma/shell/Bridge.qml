pragma Singleton
// Workspaces and windows from KWin (Plasma shares them with nobody else), through bridge/bridge.py.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: b
    property string title: ""
    property string app: ""
    property int desktop: 1
    property int count: 5
    property var used: []
    property bool fullscreen: false
    property var windows: []
    property string error: ""

    // start an app. Terminal apps (btop, vim...) open inside kitty: Quickshell's own execute() ignores that flag
    function launch(entry) {
        if (!entry) return
        if (entry.runInTerminal && entry.command && entry.command.length) Quickshell.execDetached(["kitty", "-e"].concat(entry.command))
        else entry.execute()
    }
    // a file path as a link that also works with #, ? and % in the name
    function fileUrl(p) { return "file://" + String(p).split("/").map(encodeURIComponent).join("/") }
    signal key(string name)            // a Sasy shortcut was pressed (see kwin-bridge.js)
    function send(line) { if (proc.running) proc.write(line + "\n") }
    function goTo(n) { send("desktop " + n) }
    function focus(id) { send("focus " + id) }
    function toggle(id) { send("toggle " + id) }
    function close(id) { send("close " + id) }
    // window previews for the dock (small pictures, in memory)
    signal thumbReady(string id, string path)
    function thumb(id) { send("thumb " + id) }

    Process {
        id: proc
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellDir + "/bridge/bridge.py"]
        stdout: SplitParser {
            onRead: line => {
                let d
                try { d = JSON.parse(line) } catch (e) { return }
                if (d.key === "terminal") { Quickshell.execDetached(["kitty"]); return }
                if (d.key === "files") { Quickshell.execDetached(["dolphin"]); return }
                if (d.key) { b.key(d.key); return }
                if (d.thumb) { b.thumbReady(d.thumb, d.path); return }
                if (d.thumbError) return
                if (d.error) { b.error = d.error; console.warn("sasy bridge:", d.error); return }
                b.title = d.title; b.app = d.app; b.desktop = d.desktop; b.count = d.count
                b.used = d.used; b.fullscreen = d.fullscreen; b.windows = d.windows
            }
        }
        // if the helper ever stops, start it again after a short pause
        onExited: restart.start()
    }
    Timer { id: restart; interval: 2000; onTriggered: proc.running = true }

    // touchpad gestures: 3 fingers up = Overview, down = show desktop (bridge/gestures.py)
    Process {
        id: gestures
        running: true
        command: ["python3", "-I", Quickshell.shellDir + "/bridge/gestures.py"]
        onExited: gesturesRestart.start()
    }
    Timer { id: gesturesRestart; interval: 5000; onTriggered: gestures.running = true }
}
