// Renders the Sasy start-up animation for Plymouth (run by make-boot-frames.sh):
//   progress-0001..0060   the sword charging from empty to full; Plymouth picks the frame by REAL boot progress
//                         (no loop: it only moves forward). The flames keep moving from frame to frame.
//   startup-animation-0001..0036   played once when loading is done: the full sword flashes with a shock ring and
//                         holds, fully charged. The password screen starts on that same picture and strikes.
// qml render-frames.qml -- <output-dir>
import QtQuick
import QtQuick.Window


Window {
    id: w
    width: 520; height: 520; visible: true; color: "black"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint
    readonly property string out: Qt.application.arguments[Qt.application.arguments.length - 1]
    readonly property int nProgress: 60
    readonly property int nEnd: 36
    property int i: 0                                       // 0..nProgress-1 progress, then the end frames
    readonly property bool ending: i >= nProgress
    readonly property real k: ending ? (i - nProgress) / (nEnd - 1) : i / (nProgress - 1)
    Item {
        id: shot
        width: 520; height: 520
        Rectangle { anchors.fill: parent; color: "black" }
        Item { id: scene; anchors.fill: parent
        SasyMark {
            anchors.fill: parent; intro: 1
            charge: w.ending ? 1 : w.k
            burst: w.ending && w.k < 0.85 ? w.k / 0.85 : 0      // ends at rest, as the password screen starts
            t: w.ending ? 0.9 : (w.k * 3) % 1      // flames keep moving; the end holds t = 0.9, where the password screen picks up
        }
        }
        // the strike splits the emblem open onto black: the login screen then rises from the same black

    }
    function name() {
        return w.out + "/" + (w.ending ? "startup-animation-" + String(w.i - w.nProgress + 1).padStart(4, "0")
                                       : "progress-" + String(w.i + 1).padStart(4, "0")) + ".png"
    }
    function next() {
        shot.grabToImage(r => {
            r.saveToFile(w.name())
            w.i++
            if (w.i >= w.nProgress + w.nEnd) Qt.quit(); else step.restart()
        })
    }
    Timer { id: step; interval: 50; onTriggered: w.next() }
    Timer { interval: 700; running: true; onTriggered: w.next() }
}
