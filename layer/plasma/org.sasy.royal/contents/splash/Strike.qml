// The Sasy sword strike: the finishing move when loading is done. Shared by the start-up end animation (frames)
// and the desktop's opening (the Sasy shell's Welcome.qml). Drive p from 0 to 1, once:
//   0.08-0.24  the blade of light is drawn fast along the cut line, right through the emblem (tapered like a sword
//              stroke, white-hot inside), with a bright tip
//   0.14-0.54  a four-point star and a flare where it crosses the emblem; sparks and embers fly off both sides
//   0.34-1.00  if "source" is set: the picture SPLITS along that same line; the halves slide apart and fade,
//              showing what is behind
// Fixed "random" values: it plays the same every time and renders to frames cleanly.
import QtQuick
import QtQuick.Effects

Item {
    id: s
    property real p: 0
    property Item source: null                 // the picture to split open (hidden and redrawn as two halves)
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    function clamp(x) { return Math.max(0, Math.min(1, x)) }
    function easeIn(x) { x = clamp(x); return x * x * (3 - 2 * x) }
    readonly property real swing: 1 - Math.pow(1 - clamp((p - 0.08) / 0.16), 3)  // 0..1 how much of the stroke is drawn (fast, then easing)
        readonly property real trail: 1 - clamp((p - 0.26) / 0.34)        // the stroke thins and fades after it is drawn
    readonly property real flare: p < 0.14 ? 0 : p < 0.20 ? (p - 0.14) / 0.06 : Math.max(0, 1 - (p - 0.20) / 0.34)
    readonly property real open: easeIn((p - 0.34) / 0.66)            // the split
    visible: p > 0 && p < 1

    // ---- the split: two halves of the source, cut along the -45 degree line through the middle
    readonly property real cutAngle: -45
    readonly property real far: Math.hypot(width, height)
    ShaderEffectSource { id: pic; sourceItem: s.source; hideSource: s.source !== null && s.p > 0; live: true; visible: false
                         width: s.width; height: s.height }
    ShaderEffect {                              // the two halves (split.frag.qsb)
        anchors.fill: parent
        visible: s.source !== null && s.p > 0
        property variant source: pic
        property real shift: s.open * s.far * 0.22
        property real fade: Math.pow(s.open, 1.5)
        property real angle: s.cutAngle * Math.PI / 180
        property real w: width
        property real h: height
        fragmentShader: "split.frag.qsb"
    }
    // the glowing seam inside the split
    Rectangle {
        visible: s.source !== null && s.open > 0 && s.open < 1
        x: s.cx - s.far; y: s.cy - height / 2
        width: s.far * 2; height: 4 + 30 * s.open
        rotation: s.cutAngle
        opacity: (1 - s.open) * 0.9
        gradient: Gradient { orientation: Gradient.Vertical
            GradientStop { position: 0; color: "#003d78ff" }
            GradientStop { position: 0.5; color: "#ffcfe0ff" }
            GradientStop { position: 1; color: "#003d78ff" } }
    }

    // ---- the slash: a blade of light drawn fast along the cut line, right through the emblem. Tapered like a
    //      real sword stroke (thin at both ends, widest in the middle), white-hot inside, blue outside. It is the
    //      SAME line the picture then splits on, so the cut and the opening are one move.
    Item {
        id: blade
        x: s.cx; y: s.cy
        rotation: s.cutAngle
        readonly property real len: s.far * 1.1
        // the stroke runs from the top-right end to the bottom-left end; "swing" is how much is drawn
        readonly property real from: len / 2
        readonly property real upto: len / 2 - len * s.swing
        Repeater {
            // [half-thickness, colour, opacity, blur]: glow, body, white-hot core. Each fades to nothing at both
            // ends, so the stroke looks tapered like a blade
            model: [ [30, "#2a5cff", 0.6, 1.0], [9, "#7fa8ff", 0.9, 0.6], [2.5, "#ffffff", 1.0, 0.0] ]
            Item {
                id: lay
                required property var modelData
                readonly property real th: modelData[0] * (0.3 + 0.7 * s.trail)
                x: blade.upto; y: -th - 40
                width: Math.max(1, blade.from - blade.upto); height: 2 * th + 80
                opacity: modelData[2] * s.trail
                layer.enabled: modelData[3] > 0
                layer.effect: MultiEffect { blurEnabled: true; blur: lay.modelData[3]; blurMax: 32 }
                Rectangle {
                    x: 0; y: 40; width: parent.width; height: 2 * lay.th; radius: lay.th
                    gradient: Gradient { orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                        GradientStop { position: 0.12; color: lay.modelData[1] }
                        GradientStop { position: 0.75; color: lay.modelData[1] }
                        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
                }
            }
        }
        // the tip of the stroke: a bright point with a short comet tail, only while it is being drawn
        Rectangle {
            visible: s.swing > 0 && s.swing < 1
            width: 40; height: 40; radius: 20; color: "white"
            x: blade.upto - 20; y: -20
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 28; autoPaddingEnabled: true; brightness: 0.5 }
        }
    }
    // a four-point star where the blade crosses the emblem's heart
    Repeater {
        model: [0, 90]
        Rectangle {
            required property int modelData
            width: (120 + 520 * s.flare) * (modelData ? 0.55 : 1); height: 3 + 3 * s.flare
            x: s.cx - width / 2; y: s.cy - height / 2
            rotation: s.cutAngle + 45 + modelData
            opacity: Math.min(1, 1.4 * s.flare)
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00ffffff" }
                GradientStop { position: 0.5; color: "#ffffffff" }
                GradientStop { position: 1; color: "#00ffffff" } }
        }
    }

    // ---- flare where the blade crosses the middle
    Rectangle {
        width: 220 + 200 * s.flare; height: width; radius: width / 2
        x: s.cx - width / 2; y: s.cy - height / 2
        color: "#5c8cff"; opacity: 0.45 * s.flare
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: true }
    }

    // ---- sparks and embers: struck off the cut line to both sides as the blade passes, then they drift, fall, fade
    Repeater {
        model: 120
        Rectangle {
            required property int index
            readonly property real r1: { const v = Math.sin(index * 12.9898) * 43758.5453; return v - Math.floor(v) }
            readonly property real r2: { const v = Math.sin(index * 78.233) * 24634.6345; return v - Math.floor(v) }
            readonly property real r3: { const v = Math.sin(index * 39.425) * 13758.937; return v - Math.floor(v) }
            readonly property real along: (0.5 - r1) * s.far * 1.0              // where on the cut (same order as the stroke)
            readonly property real born: 0.08 + 0.16 * r1
            readonly property real k: s.clamp((s.p - born) / (0.40 + 0.45 * r2))
            readonly property real a: s.cutAngle * Math.PI / 180
            readonly property real side: index % 2 ? 1 : -1
            readonly property real dist: (30 + 300 * r3 * r3) * (1 - Math.pow(1 - k, 2.4))
            readonly property bool ember: index % 5 === 0                        // a few bigger, slower, glowing ones
            visible: k > 0 && k < 1
            width: ember ? 6 + 5 * r2 : 2 + 3.5 * r2; height: width; radius: width / 2
            x: s.cx + Math.cos(a) * along - Math.sin(a) * side * dist + (r2 - 0.5) * 70 * k - width / 2
            y: s.cy + Math.sin(a) * along + Math.cos(a) * side * dist + (ember ? 60 : 190) * k * k - height / 2
            color: r3 > 0.62 ? "white" : r3 > 0.3 ? "#b4d2ff" : "#5c8cff"
            opacity: (1 - k * k) * (0.65 + 0.35 * r1) * (0.6 + 0.4 * Math.sin(k * 40 + index))   // they flicker
            layer.enabled: ember
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.6; blurMax: 12; autoPaddingEnabled: true; brightness: 0.3 }
        }
    }
}
