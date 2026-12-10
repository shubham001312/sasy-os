pragma Singleton
// Sasy look, taken from Sasy OS (end-4 illogical-impulse with the Sasy Royal colours).
// Dark values come from Sasy's generated colours; light values from the matching MaterialYouLight scheme
// (same wallpaper). Dark or light follows ~/.config/sasy/theme ("dark" / "light"), written by `sasy-theme`,
// so the whole shell switches at once, without a restart.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: t
    readonly property string font: "Google Sans Flex"
    readonly property string fontExpressive: "Space Grotesk"
    readonly property string icons: "Material Symbols Rounded"

    // ---- dark or light
    property bool dark: true
    FileView {
        path: Quickshell.env("HOME") + "/.config/sasy/theme"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: t.dark = text().trim() !== "light"
    }
    function pick(d, l) { return t.dark ? d : l }

    // surfaces
    readonly property color layer0: pick("#13151e", "#f8f5fc")
    readonly property color layer0Border: pick("#262934", "#dedfee")
    readonly property color layer1: pick("#191b24", "#ededfa")
    readonly property color layer1Hover: pick("#22242e", "#e4e4f1")
    readonly property color layer2: pick("#1d1f29", "#e4e4f1")
    readonly property color layer2Hover: pick("#272a35", "#dddef2")
    readonly property color layer3: pick("#282933", "#d5d6ea")
    readonly property color outlineVariant: pick("#434656", "#c4c5d9")
    readonly property color shadow: pick("#4d000000", "#26000000")
    // text
    readonly property color textLayer0: pick("#e2e1ef", "#191b24")
    readonly property color textLayer1: pick("#c4c5d9", "#434656")
    readonly property color subtext: pick("#8e90a2", "#717385")
    readonly property color inactive: pick("#4d4f5b", "#b0b2c4")
    // accents
    readonly property color primary: pick("#b8c3ff", "#3d50c8")
    readonly property color textOnPrimary: pick("#002387", "#ffffff")
    readonly property color onPrimarySoft: pick("#b3002387", "#ccffffff")    // second line on an "on" control
    readonly property color onPrimaryTint: pick("#22002387", "#33ffffff")    // circle behind an icon on "on"
    readonly property color secondaryContainer: pick("#30418a", "#dde1ff")
    readonly property color textOnSecondary: pick("#dadeff", "#141b44")
    readonly property color onSecondarySoft: pick("#b3dadeff", "#b3141b44")
    readonly property color occupied: pick("#9930418a", "#99c9cff7")
    readonly property color clock: "#99a9ff"                                  // on the wallpaper, same in both
    readonly property color green: pick("#30d158", "#1a9a55")
    readonly property color danger: pick("#ffb4ab", "#ba1a1a")
    readonly property color onDanger: pick("#690005", "#ffffff")
    readonly property color dangerSoft: pick("#33ffb4ab", "#1fba1a1a")
    readonly property color boost: pick("#d0bcff", "#7a4fd6")                 // volume above 100%
    readonly property color softTint: pick("#1affffff", "#0f000000")          // quiet circles and hovers
    readonly property color scrim: pick("#cc0b0d14", "#d9f3f1fa")             // behind the Launchpad
    readonly property color runningDot: pick("#99e2e1ef", "#99434656")
    readonly property color batteryTrack: pick("#80dadeff", "#802b3a8f")

    // older names used by parts written before the spec
    readonly property color text: textLayer0
    readonly property color dim: subtext
    readonly property color card: layer1
    readonly property color cardHover: layer1Hover
    readonly property color hairline: layer0Border
    readonly property color accent: primary
    readonly property color accent2: primary

    // frosted glass (bar, dock, dock pop-ups): see-through tint + KWin's blur behind it
    readonly property color glass: pick("#b8121420", "#c8f8f5fc")
    readonly property color glassStrong: pick("#e0121420", "#ebf8f5fc")
    readonly property color glassEdge: pick("#1fffffff", "#14000000")
    readonly property color glassGroup: pick("#12ffffff", "#0d000000")

    // shape
    readonly property int radiusSmall: 12
    readonly property int radiusNormal: 17
    readonly property int radiusLarge: 23
    readonly property int radiusWindow: 18
    readonly property int radius: 19

    // bar / dock geometry
    readonly property int barHeight: 40
    readonly property int barInset: 5

    // font sizes
    readonly property int fsSmallest: 10
    readonly property int fsSmaller: 12
    readonly property int fsSmall: 13
    readonly property int fsNormal: 15
    readonly property int fsLarge: 17
    readonly property int fsLarger: 19
    readonly property int fsHuge: 22

    // Sasy's motion: expressive curves
    readonly property list<real> curveMoveSmall: [0.42, 1.67, 0.21, 0.90, 1, 1]
    readonly property list<real> curveFast: [0.34, 0.80, 0.34, 1.00, 1, 1]
    readonly property list<real> curveMove: [0.38, 1.21, 0.22, 1.00, 1, 1]

    // shared state: the island follows the bar when it auto-hides
    property bool barShown: true
    // the bar: "auto" (default, as it always was) = hides by itself and floats over windows.
    // "fixed" = always shown, windows fit under it. ~/.config/sasy/bar
    property bool barFixed: false
    FileView {
        path: Quickshell.env("HOME") + "/.config/sasy/bar"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: t.barFixed = text().trim() === "fixed"
        onLoadFailed: t.barFixed = false
    }
    // room the bar keeps free in its middle for the Dynamic Island (0 when the island is hidden)
    property real islandGap: 0
    // a screenshot is being taken: bar and dock keep the state they had (no popping in or out)
    property bool capturing: false
    // the control centre is open: its own sliders are the feedback, so the island's level pop-up stays away
    property bool panelOpen: false
    // an app is being dragged out of the Launchpad: the dock shows, the Launchpad lets the drop through
    property bool appDragging: false
}
