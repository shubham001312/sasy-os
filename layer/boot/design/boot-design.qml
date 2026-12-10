// Sasy start-up screen design (approved 10 Dec): "SASY" in Unbounded SemiBold, letter gap 38, warm grainy colours
// (his reference picture), a soft warm glow behind, the Luma Spin loader below. Live preview: qml boot-design.qml
// Keys: F full screen, Space play again, C violet glass, - / + letter gap, W weight, Esc close.
// make-boot.sh renders the start-up pictures from THIS file (export.qml), so preview and boot always match.
import QtQuick
import QtQuick.Window
import QtQuick.Effects
Window {
    id: w
    width: 1280; height: 720; visible: true; color: "black"
    title: "Sasy boot preview"
    property real t: 0
    property int wv: 3
    property int pal: 0            // 0 warm grain (his picture), 1 violet glass; C key
    // export hooks (make-boot-assets.qml renders the start-up pictures from this very file)
    property bool exporting: false
    property real pOverride: -1
    property real blurOverride: -1
    property bool showScene: true
    property bool showWord: true
    property real bgGrain: 1
    property real breathOverride: -1
    property real doneOverride: -1
    property real loaderT: -1
    property int onlyLetter: -1      // export one letter at a time (clean crops, no neighbours' blur)
    property bool loaderOnly: false
    readonly property alias lumaItem: luma
    property real gap: 38          // space between letters when settled (px at 720 p); - / + keys change it
    readonly property real k: height / 720
    // any screen size: blurs and grain were tuned at 720 p; scale them with the screen. Qt's blur stops growing at
    // 64 px, so bigger radii use its multiplier (a soft glow loses nothing).
    function br(v) { return Math.min(64, v * k) }
    function bm(v) { return Math.max(0, v * k / 64 - 1) }
    readonly property real grainCell: Math.max(1, Math.round(height / 1080))
    readonly property real superSample: Math.min(2, 5760 / (width * Screen.devicePixelRatio))
    readonly property var weights: [[400, 400, "Regular (as you chose)"], [800, 250, "Bold SA + light SY"],
                                    [300, 300, "Light"], [600, 600, "SemiBold"], [250, 800, "Light SA + bold SY"]]
    function clamp(x) { return Math.max(0, Math.min(1, x)) }
    function ease(x) { x = clamp(x); return x * x * (3 - 2 * x) }
    function outCubic(x) { x = clamp(x); return 1 - Math.pow(1 - x, 3) }
    function bump(x, at, wide) { const d = (x - at) / wide; return Math.exp(-d * d) }
    // a believable start-up: quick, a short pause, steady, done (~8 s), then it holds
    function load(s) { const x = clamp((s - 0.5) / 3.2); return clamp(x < 0.3 ? x * 1.4 : x < 0.45 ? 0.42 + (x - 0.3) * 0.2 : 0.45 + (x - 0.45) * 1.0) }
    // timeline
    readonly property real wordIn: outCubic((t - 0.08) / 0.7)            // letters: soft focus -> sharp, spacing settles
    readonly property real flowOn: ease((t - 0.25) / 0.6)                 // the light starts to pour
    readonly property real doneT: 3.75                                    // loading reached 100 %
    readonly property real done: doneOverride >= 0 ? doneOverride : clamp((t - doneT) / 0.9)                // the loader's ending
    readonly property real breath: breathOverride >= 0 ? breathOverride : bump(t, doneT + 0.35, 0.28)                   // one breath when loading is done

    FontLoader { source: "fonts/Unbounded.ttf" }
    FrameAnimation { running: !w.exporting; onTriggered: { w.t += frameTime; if (w.t > 6.5) w.t = 0 } }

    // ---- the word (hidden source: the streams, the halo and the visible word are drawn from it)
    Item {
        id: wordLayer; anchors.fill: parent; visible: false
        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.42 - first.baselineOffset
            spacing: (w.gap + 22 * (1 - w.wordIn)) * w.k                       // optical spacing settles as it arrives
            Repeater {
                id: rep
                model: ["S", "A", "S", "Y"]
                Text {
                    required property string modelData
                    required property int index
                    text: modelData
                    renderType: Text.CurveRendering
                    font.family: "Unbounded"; font.pixelSize: 72 * w.k
                    font.variableAxes: ({ "wght": index < 2 ? w.weights[w.wv][0] : w.weights[w.wv][1] })
                    color: "white"
                    opacity: w.onlyLetter < 0 || w.onlyLetter === index ? 1 : 0
                }
            }
            Text { id: first; visible: false; text: "S"; font.family: "Unbounded"; font.pixelSize: 72 * w.k; width: 0 }
        }
    }
    // drawn at double resolution and mipmapped: clean, smooth letter edges
    ShaderEffectSource { id: wordTex; sourceItem: wordLayer; hideSource: true; live: true; mipmap: true; smooth: true
                         textureSize: Qt.size(w.width * Screen.devicePixelRatio * w.superSample, w.height * Screen.devicePixelRatio * w.superSample) }
    readonly property real baseY: (row.y + first.baselineOffset) / height
    readonly property real em: 110 / 720

    // ---- pass 1: per column, where each letter ends and how much light leaves it
    ShaderEffect {
        id: emapItem
        width: w.width; height: 1; visible: false
        property real wordTop: w.baseY - 0.75 * w.em
        property real range: 1.1 * w.em
        property var word: wordTex
        fragmentShader: "emit.frag.qsb"
    }
    ShaderEffectSource { id: emapTex; sourceItem: emapItem; hideSource: true; live: true; smooth: true }

    Item {
        id: scene; anchors.fill: parent; visible: w.showScene
        // ---- the light streams
        ShaderEffect {
            anchors.fill: parent
            property real t: w.t
            property real p: w.pOverride >= 0 ? w.pOverride : w.load(w.t)
            property real grainAmt: w.bgGrain
            property real on: w.flowOn
            property real wordTop: w.baseY - 0.75 * w.em
            property real range: 1.1 * w.em
            property real base: w.baseY
            property real aspect: width / height
            property real breath: w.breath
            property real glow: w.wordIn
        property real flowOn: 0
            property color c1: w.pal === 0 ? "#5a1408" : "#3a1d9e"
            property color c2: w.pal === 0 ? "#b8401c" : "#7a4dff"
            property color c3: w.pal === 0 ? "#e8904a" : "#ffc6f0"
            property color depth: w.pal === 0 ? "#120604" : "#08051a"
            property var emap: emapTex
            fragmentShader: "streams.frag.qsb"
        }

        // ---- halo behind the word
        MultiEffect {
            source: wordTex; anchors.fill: parent
            blurEnabled: true; blur: 1; blurMax: w.br(64); blurMultiplier: w.bm(64); colorization: 1; colorizationColor: w.pal === 0 ? "#c0481f" : "#8a6bff"; brightness: 0.1
            opacity: (0.42 + 0.35 * w.breath) * w.wordIn
        }
    }
    // the scene behind the word, blurred: what the frosted glass shows
    ShaderEffectSource { id: sceneTex; sourceItem: scene; live: true; textureSize: Qt.size(w.width / 2, w.height / 2); visible: false }
    MultiEffect { id: frostFx; source: sceneTex; anchors.fill: parent; visible: false; autoPaddingEnabled: false
                  blurEnabled: true; blur: 1; blurMax: w.br(32); blurMultiplier: w.bm(32) }
    ShaderEffectSource { id: frostTex; sourceItem: frostFx; hideSource: true; live: true }
    // the letters blurred a little: the glass's thickness (gives the curve, the rims and the bending)
    MultiEffect { id: softFx; source: wordTex; anchors.fill: parent; visible: false; autoPaddingEnabled: false
                  blurEnabled: true; blur: 1; blurMax: w.br(14); blurMultiplier: w.bm(14) }
    ShaderEffectSource { id: softTex; sourceItem: softFx; hideSource: true; live: true }
    MultiEffect { id: tightFx; source: wordTex; anchors.fill: parent; visible: false; autoPaddingEnabled: false
                  blurEnabled: true; blur: 1; blurMax: w.br(3) }
    ShaderEffectSource { id: tightTex; sourceItem: tightFx; hideSource: true; live: true }

    // ---- the visible word: frosted glass letters, arriving from soft focus
    ShaderEffect {
        id: glass
        anchors.fill: parent; visible: false
        property real base: w.baseY
        property real em: w.em
        property real lit: w.flowOn
        property real breath: w.breath
        property point px: Qt.point(1 / width, 1 / height)
        property color lilac: "#d6cbff"
        property color heat: "#ffc2ef"
        property var word: wordTex
        property var soft: softTex
        property var frost: frostTex
        fragmentShader: "glass.frag.qsb"
    }
    ShaderEffect {
        id: grain
        anchors.fill: parent; visible: false
        property real t: w.t
        property real breath: w.breath
        property real x0: row.x / width
        property real x1: (row.x + row.width) / width
        property real wTop: w.baseY - 0.62 * w.em
        property real wBot: w.baseY
        property point px: Qt.point(w.grainCell / width, w.grainCell / height)
        property color cDark: "#1a0a0c"
        property color cRed: "#c8321a"
        property color cOrange: "#e2662a"
        property color cAmber: "#f0a85a"
        property color cTeal: "#2f8e93"
        property var word: wordTex
        property var soft: softTex
        property var tight: tightTex
        fragmentShader: "grainword.frag.qsb"
    }
    MultiEffect {
        id: finalWord
        readonly property real b: w.blurOverride >= 0 ? w.blurOverride : 1 - w.wordIn
        source: w.pal === 0 ? grain : glass; anchors.fill: parent; visible: w.showWord
        blurEnabled: b > 0.001; blurMax: w.br(40); blurMultiplier: w.bm(40); blur: b
        opacity: w.exporting ? 1 : w.ease((w.t - 0.03) / 0.45)
    }
    // ---- the loader: "Luma Spin" (21st.dev, after his pick): two thin rounded outlines chase each other round a
    //      small square, stretching into pills and back into circles (2.5 s a cycle, the second one half a
    //      cycle behind). When loading is done they slide together into one circle, pulse out, and fade.
    Item {
        id: luma
        readonly property real sq: 40 * w.k                     // the square they move in (65 px in the original)
        readonly property real d: sq * 35 / 65                   // the inset step (35 px in the original)
        readonly property real lw: Math.max(1.5, 2.2 * w.k)    // line width (3 px in the original)
        readonly property real close: w.ease(w.done / 0.38)     // ending: both slide into one centred circle
        readonly property real fade: 1 - w.ease((w.done - 0.55) / 0.45)
        // the box is 3x the square so the end ripple fits inside it (the exporter grabs just this box)
        width: sq * 3; height: sq * 3
        x: Math.round((w.width - width) / 2); y: Math.round(w.height * 0.78 - height / 2)
        visible: !w.exporting || w.loaderOnly
        opacity: w.exporting ? 1 : w.ease((w.t - 0.35) / 0.3)
        readonly property real lt: w.loaderT >= 0 ? w.loaderT : w.t
        // the CSS keyframes [top, right, bottom, left] in units of the inset step; CSS "ease" between them
        readonly property var keys: [[0,1,1,0],[0,1,0,0],[1,1,0,0],[1,0,0,0],[1,0,0,1],[0,0,0,1],[0,0,1,1],[0,0,1,0],[0,1,1,0]]
        function cssEase(x) {          // cubic-bezier(.25,.1,.25,1), solved for x
            let lo = 0, hi = 1, u = x
            for (let i = 0; i < 18; i++) { u = (lo + hi) / 2; const bx = 3 * (1 - u) * (1 - u) * u * 0.25 + 3 * (1 - u) * u * u * 0.25 + u * u * u; if (bx < x) lo = u; else hi = u }
            return 3 * (1 - u) * (1 - u) * u * 0.1 + 3 * (1 - u) * u * u * 1.0 + u * u * u
        }
        function inset(ph) {
            ph = ph - Math.floor(ph)
            const f = ph * 8, i = Math.min(7, Math.floor(f)), e = cssEase(f - i)
            const A = keys[i], B = keys[i + 1]
            return [0, 1, 2, 3].map(j => A[j] + (B[j] - A[j]) * e)
        }
        Repeater {
            model: 2
            Rectangle {
                required property int index
                readonly property var ins: luma.inset(luma.lt / 2.5 + (index === 1 ? 0.5 : 0))
                readonly property real c: (luma.sq - (luma.sq - luma.d)) / 2      // centred circle inset
                readonly property real tp: (ins[0] * luma.d) * (1 - luma.close) + c * luma.close
                readonly property real rt: (ins[1] * luma.d) * (1 - luma.close) + c * luma.close
                readonly property real bt: (ins[2] * luma.d) * (1 - luma.close) + c * luma.close
                readonly property real lf: (ins[3] * luma.d) * (1 - luma.close) + c * luma.close
                x: luma.sq + lf; y: luma.sq + tp; width: luma.sq - lf - rt; height: luma.sq - tp - bt
                radius: Math.min(width, height) / 2
                color: "transparent"
                border.width: luma.lw; border.color: index === 0 ? "#ffe9d2" : "#f3b77a"
                opacity: luma.fade * (1 + 0.6 * w.bump(w.done, 0.45, 0.12))
                antialiasing: true
            }
        }
        // the ripple at the end
        Rectangle {
            readonly property real k: w.ease((w.done - 0.36) / 0.6)
            anchors.centerIn: parent
            width: (luma.sq - luma.d) * (1 + 2.6 * k); height: width; radius: width / 2
            color: "transparent"; border.width: luma.lw * (1.6 - k); border.color: "#ffd9b0"
            opacity: (1 - k) * (w.done > 0.36 ? 0.8 : 0)
            antialiasing: true
        }
    }
    // letter boxes for the exporter (window units)
    function geometry() {
        const L = []
        for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); L.push({ x: row.x + it.x, w: it.width }) }
        return { letters: L, rowX: row.x, rowW: row.width, rowY: row.y, rowH: row.height, baseY: row.y + first.baselineOffset,
                 spreadStart: 22 * w.k, W: w.width, H: w.height,
                 loaderX: luma.x, loaderY: luma.y, loaderW: luma.width }
    }

    Text {
        visible: !w.exporting
        anchors { left: parent.left; bottom: parent.bottom; margins: 18 }
        color: "#6f789c"; font.pixelSize: 14; font.family: "Inter"
        text: (w.pal === 0 ? "Warm grain" : "Violet glass") + "    Weight: " + w.weights[w.wv][2] + "    Letter gap: " + w.gap + "        C  colours     - / +  letter gap     W  change weight     Space  play again     F  full screen     Esc  close"
    }
    Item {
        focus: true; anchors.fill: parent
        Keys.onPressed: e => {
            if (e.key === Qt.Key_W) { w.wv = (w.wv + 1) % w.weights.length; w.t = 0 }
            else if (e.key === Qt.Key_C) w.pal = 1 - w.pal
            else if (e.key === Qt.Key_Minus) w.gap -= 1
            else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) w.gap += 1
            else if (e.key === Qt.Key_Space) w.t = 0
            else if (e.key === Qt.Key_F) w.visibility = w.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
            else if (e.key === Qt.Key_Escape) Qt.quit()
        }
    }
}
