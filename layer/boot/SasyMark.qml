// The Sasy start-up mark, shared by the after-login splash (drawn live) and the boot animation (rendered to
// frames by make-boot-frames.sh). It animates YOUR emblem (emblem.png: the picture recoloured to deep blue,
// transparent around the artwork; sword-mask.png: where the sword is). Nothing is redrawn:
//   - a blue flame aura burns behind the medallion (aura.frag.qsb) and grows with the charge
//   - the emblem beats like a heart, with a soft glow (no shine, no light sweep: he found that glossy)
//   - the sword charges with energy from the tip up: that is the progress sign (no bar, no spinner)
//   - when it is full: the blade flashes and a soft translucent wave spreads out; sparks rise all the time
// Properties:
//   t      0..1, loops (flames, heartbeat, sweep; and one whole charge when "charge" is not given)
//   intro  0..1, plays once at the start (the emblem slams in)
//   charge 0..1 to show real progress; leave it at -1 and the sword charges by itself once per loop
//   burst  0..1 flash when the charge completes (only used with a real "charge")
//   spark  show the white spark at the energy's edge
import QtQuick
import QtQuick.Effects

Item {
    id: mark
    property real t: 0
    property real intro: 1
    property real charge: -1
    property real burst: 0
    property bool spark: true          // the white spark riding the rising edge (the wallpaper shows it only while charging)
    implicitWidth: 600; implicitHeight: 600
    readonly property real size: Math.min(width, height) * 0.65      // the emblem on screen
    readonly property real cx: width / 2
    readonly property real cy: height / 2                            // the medallion's circle is centred here
    function ease(x) { x = Math.max(0, Math.min(1, x)); return 1 - Math.pow(1 - x, 3) }
    function bump(x, at, wide) { const d = (x - at) / wide; return Math.exp(-d * d) }
    // two heartbeats per loop: a strong beat, then a softer one
    readonly property real beat: bump(t, 0.05, 0.028) + 0.6 * bump(t, 0.16, 0.03) + bump(t, 0.55, 0.028) + 0.6 * bump(t, 0.66, 0.03)
    // the charge: real progress if given, else it fills during the loop, holds, bursts and drains
    readonly property real level: charge >= 0 ? Math.max(0, Math.min(1, charge))
        : t < 0.70 ? 1 - Math.pow(1 - t / 0.70, 1.6) : t < 0.82 ? 1 : Math.max(0, 1 - (t - 0.82) / 0.14)
    readonly property real boom: charge >= 0 ? burst : bump(t, 0.745, 0.035)
    // the whole-emblem flash is for the reveal only. A full charge must NOT whiten the wolf (it became hard to
    // see): then only the sword flashes, with the shock ring
    readonly property real flash: intro < 1 ? bump(intro, 0.62, 0.16) : 0
    readonly property real shown: ease(intro * 1.5)

    // ---- flame aura behind the medallion
    ShaderEffect {
        id: aura
        property real t: mark.t
        property real power: (0.58 + 0.30 * mark.level + 0.12 * mark.beat + 0.10 * mark.boom) * mark.shown
        property real rim: (0.328 * mark.size) / (width / 2)
        width: mark.size * 1.52; height: width
        x: mark.cx - width / 2; y: mark.cy - height / 2
        fragmentShader: "aura.frag.qsb"
        opacity: mark.shown
    }

    Item {
        id: stage
        // the picture's circle is a little above its middle: place the picture so the circle sits on (cx, cy)
        x: mark.cx - mark.size / 2; y: mark.cy - mark.size * 0.461; width: mark.size; height: mark.size
        transformOrigin: Item.Center
        scale: (1.16 - 0.16 * mark.shown) * (1 + 0.02 * mark.beat + 0.012 * mark.boom)

        // glow behind the emblem: the picture itself, blurred; it swells with each beat
        MultiEffect {
            anchors.fill: art; source: art
            blurEnabled: true; blur: 1; blurMax: 48; autoPaddingEnabled: true
            saturation: 0.3
            opacity: Math.min(0.7, 0.32 + 0.28 * mark.beat + 0.4 * mark.flash) * mark.shown
            scale: 1.03 + 0.04 * mark.beat
        }
        Image {
            id: art
            anchors.fill: parent
            source: "emblem.png"; smooth: true; mipmap: true
            opacity: mark.shown
        }
        // light on the artwork only (masked by the picture's own shape): the flash of the reveal
        Item {
            id: lights
            anchors.fill: parent; visible: false
            // (the slanted light sweep that ran across the emblem was removed 9 Dec: it looked glossy and generic)
            Rectangle { anchors.fill: parent; color: "#dbe6ff"; opacity: 0.55 * mark.flash }
        }
        MultiEffect { anchors.fill: parent; source: lights; maskEnabled: true; maskSource: art; opacity: mark.shown }

        // ---- the sword charging: energy rises from the tip to the hilt (only on the sword's own pixels)
        Item {
            id: energy
            anchors.fill: parent; visible: false
            readonly property real tip: parent.height * 0.925                  // the sword's tip (bottom) and hilt (top)
            readonly property real hilt: parent.height * 0.085
            readonly property real front: tip - (tip - hilt) * mark.level      // how high the energy has climbed
            Rectangle {
                x: parent.width * 0.36; width: parent.width * 0.28
                y: energy.front; height: Math.max(0, energy.tip - energy.front)
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ffffffff" }             // white-hot at the rising edge
                    GradientStop { position: 0.12; color: "#ffbfe0ff" }
                    GradientStop { position: 0.5; color: "#ff5aa0ff" }
                    GradientStop { position: 1; color: "#ff3d78ff" }
                }
            }
        }
        Image { id: swordShape; anchors.fill: parent; source: "sword-mask.png"; visible: false; smooth: true; mipmap: true }
        MultiEffect {                                   // the energy's own glow
            anchors.fill: parent; source: swordLit
            // a tight glow, so the light stays on the blade and does not spill over the wolf's face
            blurEnabled: true; blur: 1; blurMax: 12; autoPaddingEnabled: true
            opacity: (0.50 + 0.35 * mark.boom) * mark.shown
        }
        MultiEffect { id: swordLit; anchors.fill: parent; source: energy; maskEnabled: true; maskSource: swordShape
                      opacity: mark.shown; layer.enabled: true
                      brightness: 0.35 * mark.boom }                // full charge: the blade itself flashes
        Rectangle {                                     // a bright spark riding the rising edge
            visible: mark.spark && mark.level > 0.02 && mark.level < 0.995
            width: parent.width * 0.05; height: width; radius: width / 2
            x: parent.width * 0.493 - width / 2; y: energy.front - height / 2
            color: "white"
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 22; autoPaddingEnabled: true; brightness: 0.3 }
        }
    }

    // shock WAVE: at the reveal, and when the sword is fully charged. A soft translucent swell of light that
    // spreads out and thins (two blurred bands, the second one following the first), not a drawn line: he asked for
    // "a wave, not a line, translucent" (9 Dec).
    Repeater {
        model: [ [0.0, 0.085, 0.42], [0.16, 0.05, 0.26] ]          // [delay, thickness (of size), strength]
        Rectangle {
            id: wave
            required property var modelData
            readonly property real k0: mark.intro < 1 ? Math.max(0, Math.min(1, (mark.intro - 0.5) / 0.5))
                : mark.charge >= 0 ? mark.burst : Math.max(0, Math.min(1, (mark.t - 0.745) / 0.2))
            readonly property real k: Math.max(0, Math.min(1, (k0 - modelData[0]) / (1 - modelData[0])))
            visible: k > 0.001 && k < 0.999
            width: mark.size * (0.62 + 0.95 * (1 - Math.pow(1 - k, 2))); height: width; radius: width / 2
            x: mark.cx - width / 2; y: mark.cy - height / 2
            color: "transparent"
            border.width: Math.max(2, mark.size * modelData[1] * (1 - 0.6 * k)); border.color: "#5c8cff"
            opacity: modelData[2] * Math.sin(Math.PI * Math.pow(k, 0.7))          // swells in, fades out
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 40; autoPaddingEnabled: true }
        }
    }

    // sparks drifting up around the emblem (fixed "random" places, so the loop repeats exactly); more when charged
    Repeater {
        model: 22
        Rectangle {
            required property int index
            readonly property real seed: Math.sin(index * 12.9898) * 43758.5453
            readonly property real r1: seed - Math.floor(seed)
            readonly property real r2: (seed * 1.7) - Math.floor(seed * 1.7)
            readonly property real p: (mark.t * (index % 2 ? 1 : 2) + r1) % 1
            width: 2 + 3 * r2; height: width; radius: width / 2
            x: mark.cx + (r2 - 0.5) * mark.size * 1.0 + Math.sin((p + r1) * 6.283) * 8
            y: mark.cy + mark.size * 0.40 - p * mark.size * (0.6 + 0.4 * r1)
            color: r2 > 0.5 ? "#6aa0ff" : "#b4d2ff"
            opacity: Math.sin(Math.PI * p) * (0.25 + 0.55 * r1) * (0.45 + 0.55 * mark.level)
                     * (mark.intro >= 1 ? 1 : Math.max(0, (mark.intro - 0.7) / 0.3))
        }
    }
}
