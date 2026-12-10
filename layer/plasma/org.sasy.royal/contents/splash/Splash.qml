// Sasy splash: shown after you log in, until the desktop is ready. On black with a quiet backdrop (a soft glow,
// mist along the bottom, far sparks): your emblem with its flame aura (SasyMark.qml), the sword charging as the
// desktop loads, and a welcome line from welcome.js.
import QtQuick
import QtQuick.Effects
import "welcome.js" as Welcome

Rectangle {
    id: root
    property int stage                       // set by Plasma: 1 (start) .. 6 (desktop ready)
    // instant: the Sasy shell reuses this picture, already finished, for the sword strike that opens the desktop
    // (Welcome.qml), so the step from this splash to the desktop has no jump
    property bool instant: false
    property alias mark: mark
    color: "black"

    // progress: it creeps by itself, jumps ahead with Plasma's real stages, and is only full when the desktop is ready
    property real creep: 0
    // a small creep only, so the sword mostly follows Plasma's REAL loading stages
    NumberAnimation on creep { from: 0; to: 0.5; duration: 6000; easing.type: Easing.OutCubic; running: !root.instant }
    property bool ready: stage >= 6 || testDone || instant
    property bool testDone: false
    Timer { interval: 6500; running: true; onTriggered: root.testDone = true }     // (test mode never reaches stage 6)
    readonly property real target: ready ? 1 : Math.max(creep, Math.min(0.94, stage / 6))
    onReadyChanged: if (ready && !instant) finish.start()
    SequentialAnimation {
        id: finish
        PauseAnimation { duration: 450 }                                           // let the sword fill up
        NumberAnimation { target: mark; property: "burst"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    }

    // ---- background, kept quiet so the emblem stays the focus
    property real drift: 0                                   // 0..1, one slow loop for the mist and the far sparks
    NumberAnimation on drift { from: 0; to: 1; duration: 18000; loops: Animation.Infinite }
    Item {
        id: backdrop
        anchors.fill: parent
        opacity: root.instant ? 1 : 0
        NumberAnimation on opacity { from: 0; to: 1; duration: 1400; easing.type: Easing.OutCubic; running: !root.instant }

        // a soft deep-blue glow behind the emblem (drawn once, then only its strength breathes)
        Rectangle {
            width: Math.min(parent.width, parent.height) * 0.95; height: width; radius: width / 2
            anchors.centerIn: parent; anchors.verticalCenterOffset: -parent.height * 0.04
            color: "#0a1f6e"
            opacity: 0.30 + 0.06 * Math.sin(root.drift * 2 * Math.PI * 3)
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: true }
        }
        // slow mist along the bottom: three wide soft clouds sliding sideways
        Repeater {
            model: [[0.10, 0.92, 0.55, "#0b2a8a", 1], [0.55, 0.97, 0.70, "#102f9c", -1], [0.80, 0.90, 0.45, "#0a2478", 1]]
            Rectangle {
                required property var modelData
                width: parent.width * modelData[2]; height: parent.height * 0.22; radius: height / 2
                x: parent.width * modelData[0] - width / 2 + Math.sin(root.drift * 2 * Math.PI) * parent.width * 0.06 * modelData[4]
                y: parent.height * modelData[1] - height / 2
                color: modelData[3]; opacity: 0.34
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: true }
            }
        }
        // far sparks rising slowly over the whole screen, twinkling
        Repeater {
            model: 54
            Rectangle {
                required property int index
                readonly property real s1: (Math.sin(index * 78.233) * 43758.5453) % 1
                readonly property real r1: s1 < 0 ? s1 + 1 : s1
                readonly property real s2: (Math.sin(index * 39.425) * 24634.6345) % 1
                readonly property real r2: s2 < 0 ? s2 + 1 : s2
                readonly property real p: (root.drift * (1 + index % 3) + r1) % 1
                width: 1.5 + 2.2 * r2; height: width; radius: width / 2
                x: backdrop.width * r2 + Math.sin((p + r1) * 6.283) * 14
                y: backdrop.height * (1.05 - 1.1 * p)
                color: index % 4 === 0 ? "#cfe0ff" : "#5c8cff"
                opacity: Math.sin(Math.PI * p) * (0.12 + 0.34 * r1) * (0.6 + 0.4 * Math.sin(root.drift * 2 * Math.PI * 9 + index))
            }
        }
    }

    Item {
        anchors.centerIn: parent
        width: 600; height: 680
        scale: Math.max(1, root.height / 900)
        SasyMark {
            id: mark
            width: 600; height: 600
            intro: root.instant ? 1 : 0
            NumberAnimation on intro { from: 0; to: 1; duration: 1000; easing.type: Easing.OutQuad; running: !root.instant }
            NumberAnimation on t { from: 0; to: 1; duration: 2600; loops: Animation.Infinite }
            charge: root.target
            Behavior on charge { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 548 + (1 - mark.intro) * 14
            text: Welcome.greeting(new Date().getHours())
            color: "#e6edff"
            font.family: "Google Sans Flex"; font.pixelSize: 30; font.weight: 400
            opacity: Math.max(0, (mark.intro - 0.55) / 0.45)
        }
        Text {
            id: status
            anchors.horizontalCenter: parent.horizontalCenter
            y: 604
            text: Welcome.status(mark.charge)
            color: "#7fa8ff"
            font.family: "Google Sans Flex"; font.pixelSize: 14; font.weight: 500
            font.letterSpacing: 3; font.capitalization: Font.AllUppercase
            opacity: Math.max(0, (mark.intro - 0.7) / 0.3)
            // a soft pop of the line each time the words change
            onTextChanged: pop.restart()
            NumberAnimation { id: pop; target: status; property: "scale"; from: 0.92; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
    }
}
