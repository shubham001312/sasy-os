pragma Singleton
// You: name and the ONE profile picture of the system (/var/lib/AccountsService/icons/<user>, set by sasy-avatar
// or Plasma's Users page). Reloads by itself when the picture changes.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: p
    readonly property string user: Quickshell.env("USER")
    property string name: user
    readonly property string picturePath: "/var/lib/AccountsService/icons/" + user
    property int version: 0                       // bumps when the picture changes, so Images reload
    readonly property string picture: "file://" + picturePath + "#" + version
    function change() { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/sasy-avatar", "pick"]) }

    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$USER" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: { const n = text.trim(); if (n) p.name = n } }
    }
    FileView {
        path: p.picturePath
        watchChanges: true; printErrors: false; blockLoading: false
        onFileChanged: p.version++
    }
}
