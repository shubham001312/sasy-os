// Sasy password screen (SDDM greeter theme, layer/sddm/sasy -> /usr/share/sddm/themes/sasy).
// It continues the start-up: it opens on the very same picture the start-up ends on (the emblem, sword fully
// charged, on black, in the middle); the emblem then glides into the place of your profile picture and the
// sign-in page appears around it: Sasy Royal wallpaper (soft, darkened), clock, your one profile
// picture, your name, the password field. You can type your password at once.
// Test (draws a window, does not log in): sddm-greeter-qt6 --test-mode --theme <this folder>
import QtQuick
import QtQuick.Effects
import SddmComponents 2.0 as Sddm

Rectangle {
    id: root
    width: 1920; height: 1080
    color: "black"
    readonly property real u: Math.min(width / 1920, height / 1080) * 1.25     // the desktop's 1.25 scale
    readonly property color ink: "#e6edff"
    readonly property color soft: "#a9b6d8"
    readonly property color accent: "#9fb0d8"
    FontLoader { id: sans; source: "GoogleSansFlex.ttf" }
    readonly property string font: sans.status === FontLoader.Ready ? sans.name : "sans-serif"

    // ---- who signs in: the last user (you), with the system's one profile picture
    property string user: userModel.lastUser          // empty on the very first start: then the first user
    property string userName: user
    property string face: user ? "/var/lib/AccountsService/icons/" + user : ""
    Repeater {
        model: userModel
        Item {
            required property string name
            required property string realName
            required property string icon
            Timer { interval: 1; running: true; onTriggered: if (!root.user) root.user = parent.name }
            readonly property bool me: name === root.user
            onMeChanged: if (me) apply()
            function apply() {
                if (realName) root.userName = realName
                // the picture is always the system's one file (AccountsService); the login screen's own user
                // cannot read ~/.face.icon in your home
            }
            Component.onCompleted: if (me) apply()
        }
    }

    // ---- the sign-in page (revealed by the strike). Each part arrives a little after the one before it.
    function arrive(from) { const x = Math.max(0, Math.min(1, (intro.p - from) / 0.30)); return 1 - Math.pow(1 - x, 3) }
    property real drift: 0                                   // one slow loop for the page's quiet motion
    NumberAnimation on drift { from: 0; to: 1; duration: 20000; loops: Animation.Infinite }
    function greeting() {
        const h = new Date().getHours()
        return h < 5 ? "Still up, boss?" : h < 12 ? "Good morning, boss" : h < 17 ? "Good afternoon, boss"
             : h < 22 ? "Good evening, boss" : "Late night, boss"
    }
    Item {
        id: page
        anchors.fill: parent
        // wallpaper: kept recognisable (light blur), slowly breathing in size; darkened at the edges
        Image {
            id: wall
            anchors.fill: parent
            source: config.background || "/opt/sasy/wallpapers/sasy-royal-v1.png"
            fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: false
        }
        MultiEffect {
            anchors.fill: parent; source: wall
            blurEnabled: true; blur: 0.28; blurMax: 32; brightness: -0.06; saturation: 0.12
            scale: 1.06 - 0.03 * root.arrive(0.34) + 0.012 * Math.sin(root.drift * 2 * Math.PI)
        }
        Rectangle { anchors.fill: parent                      // vignette, top to bottom
            gradient: Gradient {
                GradientStop { position: 0; color: "#8a02040c" }
                GradientStop { position: 0.35; color: "#3002040c" }
                GradientStop { position: 0.7; color: "#5502040c" }
                GradientStop { position: 1; color: "#c002040c" } } }
        // sparks rising, as in the start-up
        Repeater {
            model: 46
            Rectangle {
                required property int index
                readonly property real r1: { const v = Math.sin(index * 78.233) * 43758.5453; return v - Math.floor(v) }
                readonly property real r2: { const v = Math.sin(index * 39.425) * 24634.6345; return v - Math.floor(v) }
                readonly property real k: (root.drift * (1 + index % 3) + r1) % 1
                width: (1.5 + 2.5 * r2) * root.u; height: width; radius: width / 2
                x: page.width * r2 + Math.sin((k + r1) * 6.283) * 16
                y: page.height * (1.05 - 1.1 * k)
                color: index % 4 === 0 ? "#dbe6ff" : "#6f9bff"
                opacity: Math.sin(Math.PI * k) * (0.15 + 0.4 * r1)
            }
        }

        // ---- clock (slides down into place)
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.055 - 26 * (1 - root.arrive(0.30))
            opacity: root.arrive(0.30)
            Text { id: clock; anchors.horizontalCenter: parent.horizontalCenter
                   color: root.ink; font.family: root.font; font.pixelSize: Math.round(84 * root.u); font.weight: 200
                   style: Text.Raised; styleColor: "#55000010"
                   text: Qt.formatTime(new Date(), "hh:mm") }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 12 * root.u
                Rectangle { width: 26 * root.u; height: 1; color: "#667fa8ff"; anchors.verticalCenter: parent.verticalCenter }
                Text { id: date; color: root.soft; font.family: root.font; font.pixelSize: Math.round(17 * root.u); font.weight: 400
                       font.letterSpacing: 1.5; font.capitalization: Font.AllUppercase
                       text: Qt.formatDate(new Date(), "dddd  ·  d MMMM") }
                Rectangle { width: 26 * root.u; height: 1; color: "#667fa8ff"; anchors.verticalCenter: parent.verticalCenter }
            }
            Timer { interval: 1000; running: true; repeat: true
                    onTriggered: { clock.text = Qt.formatTime(new Date(), "hh:mm"); date.text = Qt.formatDate(new Date(), "dddd  ·  d MMMM") } }
        }

        // ---- you: the emblem as your picture inside an engraved ring, the greeting, your name, and the SWORD.
        //      No card, no box, no button (he found the glass card and the blue pill generic, 9 Dec).
        Item {
            id: you
            width: Math.round(420 * root.u); height: col.implicitHeight
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.30
            // a soft dark pool behind it, so everything reads on any wallpaper
            Rectangle { anchors.centerIn: parent; width: parent.width * 1.5; height: parent.height * 1.35; radius: height / 2
                        color: "#02040c"; opacity: 0.55 * root.arrive(0.40)
                        layer.enabled: true
                        layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: true } }
            Column {
                id: col
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(10 * root.u)

                // your picture IS the emblem: drawn as itself, its own ring is the edge. No extra circle around
                // it, nothing turning, no animation here (his words, 9 Dec). The sword reaches a little below the ring.
                Item {
                    id: face
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.round(168 * root.u); height: width            // = the emblem's ring
                    Image {
                        // emblem-hd.png: the ring is 68.5% of the picture and sits in its middle
                        anchors.centerIn: parent
                        width: parent.width / 0.685; height: width
                        source: "emblem-hd.png"; sourceSize: Qt.size(1024, 1024); smooth: true; mipmap: true
                        opacity: Math.max(0, Math.min(1, (intro.q - 0.86) / 0.14))      // the arriving emblem becomes it
                    }
                }
                Item { width: 1; height: Math.round(34 * root.u) }              // room for the sword's tip
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.greeting(); color: "#9fb0d8"
                       opacity: root.arrive(0.62)
                       font.family: root.font; font.pixelSize: Math.round(12 * root.u); font.weight: 500
                       font.letterSpacing: 2.5 + 6 * (1 - root.arrive(0.62)); font.capitalization: Font.AllUppercase }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.userName; color: root.ink
                       opacity: root.arrive(0.66)
                       font.family: root.font; font.pixelSize: Math.round(30 * root.u); font.weight: 400 }
                Item { width: 1; height: Math.round(10 * root.u) }

                // ---- the sword: your password charges it. It lies under your name (pommel, grip, guard, blade).
                //      Each character lights one more part of the blade and a spark rides the edge of the light,
                //      like the sword of the start-up. Enter draws it. A wrong password: the light drains, it shakes.
                Item {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.round(360 * root.u); height: Math.round(34 * root.u)
                    opacity: root.arrive(0.70)
                    property real shake: 0
                    transform: Translate { x: 14 * Math.sin(field.shake * Math.PI * 6) * (1 - field.shake) }
                    NumberAnimation { id: shakeAnim; target: field; property: "shake"; from: 0; to: 1; duration: 520 }
                    // characters for a full blade: your password's length if you gave it (theme.conf.user
                    // passLength, set by ./sasy-root.sh boot-look; only the number is stored), else 14
                    readonly property int full: Number(config.passLength) > 0 ? Number(config.passLength) : 14
                    property real level: Math.min(1, pass.text.length / full)
                    Behavior on level { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    property real drawn: root.arrive(0.70)                           // the sword draws itself in, from the hilt
                    onLevelChanged: sword.requestPaint()
                    onDrawnChanged: sword.requestPaint()
                    Canvas {
                        id: sword
                        anchors.fill: parent
                        property bool lit: pass.activeFocus
                        onLitChanged: requestPaint()
                        property bool bad: root.failed
                        onBadChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            const u = root.u, h = height, my = h / 2
                            const x0 = 6 * u, grip = 34 * u, gx = x0 + 8 * u + grip, tip = width - 4 * u
                            const steel = bad ? "#c58a9c" : "#7f8fb8", bright = lit ? "#c8d6ff" : "#9fb0d8"
                            function shape() {                                   // the whole sword as one outline
                                c.beginPath()
                                c.arc(x0 + 4 * u, my, 4 * u, 0, Math.PI * 2)                        // pommel
                                c.rect(x0 + 8 * u, my - 2 * u, grip, 4 * u)                           // grip
                                c.rect(gx, my - 11 * u, 4 * u, 22 * u)                                // guard
                                c.moveTo(gx + 4 * u, my - 3.6 * u)                                    // blade, tapering to the tip
                                c.lineTo(tip - 26 * u, my - 2.2 * u); c.lineTo(tip, my)
                                c.lineTo(tip - 26 * u, my + 2.2 * u); c.lineTo(gx + 4 * u, my + 3.6 * u); c.closePath()
                            }
                            c.save()
                            c.beginPath(); c.rect(0, 0, width * field.drawn, h); c.clip()
                            shape(); c.fillStyle = "#1a2550"; c.globalAlpha = 0.9; c.fill()             // the cold sword
                            c.globalAlpha = 1; c.lineWidth = 1; c.strokeStyle = steel; shape(); c.stroke()
                            // grip wrap and the blade's middle line (the fuller): small engraved details
                            c.strokeStyle = steel; c.globalAlpha = 0.7
                            for (let i = 1; i < 6; i++) { const x = x0 + 8 * u + i * grip / 6; c.beginPath(); c.moveTo(x - 1.5 * u, my - 2 * u); c.lineTo(x + 1.5 * u, my + 2 * u); c.stroke() }
                            c.beginPath(); c.moveTo(gx + 8 * u, my); c.lineTo(tip - 40 * u, my); c.stroke()
                            // the charge: light from the guard towards the tip
                            const bx = gx + 4 * u, front = bx + (tip - bx) * field.level
                            if (field.level > 0.001) {
                                c.globalAlpha = 1
                                c.save(); c.beginPath(); c.rect(bx, 0, front - bx, h); c.clip()
                                const g = c.createLinearGradient(bx, 0, front, 0)
                                g.addColorStop(0, "#5c8cff"); g.addColorStop(0.7, "#bfe0ff"); g.addColorStop(1, "#ffffff")
                                c.fillStyle = bad ? "#c58a9c" : g; shape(); c.fill()
                                c.restore()
                                c.fillStyle = "#ffffff"; c.beginPath(); c.arc(front, my, 2.6 * u, 0, Math.PI * 2); c.fill()   // the spark
                            }
                            c.restore()
                        }
                    }
                    TextInput {                               // the real (unseen) password field
                        id: pass
                        anchors.fill: parent; opacity: 0
                        echoMode: TextInput.Password; focus: true
                        cursorVisible: false
                        onAccepted: root.signIn()
                        onTextChanged: root.failed = false
                    }
                    MouseArea { anchors.fill: parent; onClicked: pass.forceActiveFocus() }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    opacity: root.arrive(0.74)
                    text: root.busy ? "Drawing the sword..." : root.failed ? "Wrong password. The blade went cold."
                        : keyboard.capsLock ? "Caps Lock is on" : pass.text.length ? "Enter to draw the sword" : "Type your password to charge the sword"
                    color: root.failed ? "#e0a3b4" : keyboard.capsLock ? root.ink : "#8090b8"
                    font.family: root.font; font.pixelSize: Math.round(12 * root.u); font.letterSpacing: 0.5
                }
            }
        }

        // ---- Sasy OS, bottom left: the emblem and the name
        Row {
            anchors { left: parent.left; bottom: parent.bottom; margins: 28 * root.u }
            spacing: 10 * root.u
            opacity: 0.9 * root.arrive(0.60)
            Image { source: "emblem.png"; width: 34 * root.u; height: width; sourceSize: Qt.size(128, 128); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter }
            Column { anchors.verticalCenter: parent.verticalCenter
                Text { text: "Sasy OS"; color: root.ink; font.family: root.font; font.pixelSize: Math.round(15 * root.u); font.weight: 500 }
                Text { text: sddm.hostName || ""; visible: text !== ""; color: "#7f8fb8"; font.family: root.font; font.pixelSize: Math.round(11 * root.u) } }
        }

        // ---- power, bottom right (the name shows when you point at one)
        Row {
            anchors { right: parent.right; bottom: parent.bottom; margins: 28 * root.u }
            spacing: 10 * root.u
            opacity: root.arrive(0.60)
            Repeater {
                model: [ { sym: "restart_alt", tip: "Restart", ok: sddm.canReboot, run: () => sddm.reboot() },
                         { sym: "power_settings_new", tip: "Shut down", ok: sddm.canPowerOff, run: () => sddm.powerOff() } ]
                Rectangle {
                    id: pb
                    required property var modelData
                    visible: modelData.ok
                    height: 44 * root.u; radius: height / 2
                    width: pm.containsMouse ? plabel.implicitWidth + 58 * root.u : height
                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    color: pm.containsMouse ? "#3d5c8cff" : "#24ffffff"
                    border.width: 1; border.color: "#33ffffff"
                    clip: true
                    Text { x: 12 * root.u; anchors.verticalCenter: parent.verticalCenter; text: pb.modelData.sym; color: root.ink
                           font.family: "Material Symbols Rounded"; font.pixelSize: Math.round(20 * root.u) }
                    Text { id: plabel; x: 40 * root.u; anchors.verticalCenter: parent.verticalCenter; text: pb.modelData.tip; color: root.ink
                           opacity: pm.containsMouse ? 1 : 0; font.family: root.font; font.pixelSize: Math.round(13 * root.u) }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: pb.modelData.run() }
                }
            }
        }
    }

    property bool failed: false
    property bool busy: false
    function signIn() {
        if (!pass.text.length || busy) return
        busy = true
        sddm.login(root.user, pass.text, sessionModel.lastIndex)
    }
    Connections {
        target: sddm
        function onLoginFailed() { root.busy = false; root.failed = true; pass.text = ""; shakeAnim.restart(); pass.forceActiveFocus() }
        function onLoginSucceeded() { root.busy = false }
    }

    // ---- the arrival (no slash, nothing glossy: his choice, 9 Dec). The page opens on the start-up's last
    //      picture: the emblem, sword charged, centred on black. Then the emblem glides up and shrinks into the
    //      place of your profile picture (which IS the emblem) while the black lifts and the page appears around
    //      it; a few soft embers drift off it on the way. One smooth move, about 1.7 s.
    Item {
        id: intro
        anchors.fill: parent
        property real p: 0                                        // 0..1, played once
        readonly property real q: { const x = Math.max(0, Math.min(1, (p - 0.08) / 0.72)); return x * x * (3 - 2 * x) }   // the glide
        // from: the middle of the screen, 520 px (where and how big the start-up draws it)
        // to: the profile picture's centre; sized so the emblem's ring matches the ring in the picture
        readonly property real toSize: Math.round(168 * root.u) / 0.4264      // SasyMark's ring is 42.64% of its width
        readonly property real toX: root.width / 2
        readonly property real toY: you.y + Math.round(84 * root.u)             // the middle of the emblem's ring
        Rectangle { anchors.fill: parent; color: "black"; opacity: 1 - Math.max(0, Math.min(1, (intro.p - 0.10) / 0.50)) }
        // embers: they leave the flame ring as the emblem starts to move, rise slowly and fade (flat dots, no glow)
        Repeater {
            model: 54
            Rectangle {
                required property int index
                readonly property real r1: { const v = Math.sin(index * 12.9898) * 43758.5453; return v - Math.floor(v) }
                readonly property real r2: { const v = Math.sin(index * 78.233) * 24634.6345; return v - Math.floor(v) }
                readonly property real r3: { const v = Math.sin(index * 39.425) * 13758.937; return v - Math.floor(v) }
                readonly property real born: 0.06 + 0.30 * r1
                readonly property real k: Math.max(0, Math.min(1, (intro.p - born) / (0.45 + 0.25 * r2)))
                readonly property real ang: r3 * 2 * Math.PI
                visible: k > 0 && k < 1
                width: 2 + 3 * r2; height: width; radius: width / 2
                x: root.width / 2 + Math.cos(ang) * (150 + 40 * r1) + Math.cos(ang) * 70 * k + Math.sin(k * 5 + index) * 10 - width / 2
                y: root.height / 2 + Math.sin(ang) * (150 + 40 * r1) - (90 + 160 * r2) * k - height / 2
                color: r3 > 0.6 ? "#cfe0ff" : "#5c8cff"
                opacity: Math.sin(Math.PI * k) * (0.5 + 0.4 * r1)
            }
        }
        SasyMark {
            id: mark
            width: 520 + (intro.toSize - 520) * intro.q; height: width
            x: root.width / 2 + (intro.toX - root.width / 2) * intro.q - width / 2
            y: root.height / 2 + (intro.toY - root.height / 2) * intro.q - height / 2
            intro: 1; charge: 1; t: 0.9; spark: false
            opacity: 1 - Math.max(0, Math.min(1, (intro.q - 0.86) / 0.14))     // hands over to the (identical) profile picture
            visible: opacity > 0
        }
    }
    SequentialAnimation {
        running: true
        PauseAnimation { duration: 300 }
        NumberAnimation { target: intro; property: "p"; from: 0; to: 1; duration: 1700 }
    }
    Component.onCompleted: pass.forceActiveFocus()
}
