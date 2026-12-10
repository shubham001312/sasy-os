// Renders the Sasy start-up pictures from boot-design.qml, at the size of the screen it runs on. make-boot.sh runs it
// inside a hidden virtual screen (1920x1080, 2560x1440, 3840x2160; scale 1), so nothing shows on the real screen:
//   qml export.qml -- [quick] <out-dir>
//   glow.png, glow-bright.png       the warm light behind the word (normal, and the "breath" at the end)  [full screen]
//   L<i>-sharp/-blur/-bright.png    each letter alone (sharp; soft focus for the intro; bright for the breath) [full screen]
//   loop-NNN.png                    the Luma Spin loader, one 2.5 s cycle at 60 fps (150 frames)        [loader box only]
//   end-<v>-NN.png                  its ending (54 frames), started from loop frame 15*v (v = 0..9)     [loader box only]
// The last line printed, "GEOM {...}", gives the screen size, the loader box and the intro spread in pixels.
import QtQuick
import QtQuick.Window
Loader {
    id: ex
    source: "boot-design.qml"
    readonly property string out: Qt.application.arguments[Qt.application.arguments.length - 1]
    readonly property bool quick: Qt.application.arguments.indexOf("quick") >= 0     // check run: no loader frames
    property var jobs: []
    property int n: 0
    function pad(v, k) { return String(v).padStart(k, "0") }
    onLoaded: {
        const d = item
        d.flags = Qt.FramelessWindowHint
        d.visibility = Window.FullScreen
        d.exporting = true; d.t = 3.0; d.pal = 0; d.bgGrain = 0
        const J = []
        const base = { showScene: false, showWord: false, loaderOnly: false, onlyLetter: -1, pOverride: 1,
                       breathOverride: 0, blurOverride: -1, doneOverride: 0, loaderT: 0 }
        const job = (name, small, o) => J.push([name, small, Object.assign({}, base, o)])
        job("glow", false, { showScene: true })
        job("glow-bright", false, { showScene: true, breathOverride: 1 })
        for (let i = 0; i < 4; i++) {
            job("L" + i + "-sharp", false, { showWord: true, onlyLetter: i })
            job("L" + i + "-blur", false, { showWord: true, onlyLetter: i, blurOverride: 1 })
            job("L" + i + "-bright", false, { showWord: true, onlyLetter: i, breathOverride: 1 })
        }
        for (let f = 0; f < 150; f++) if (!ex.quick || f === 40) job("loop-" + pad(f, 3), true, { loaderOnly: true, loaderT: f / 60 })
        for (let v = 0; v < 10; v++)
            for (let j = 0; j < 54; j++) if (!ex.quick || (v === 0 && j === 30))
                job("end-" + v + "-" + pad(j, 2), true, { loaderOnly: true, loaderT: (15 * v + j) / 60, doneOverride: j / 53 })
        jobs = J
        startup.start()                 // let the window go full screen first
    }
    Timer { id: startup; interval: 1500; onTriggered: step.start() }
    Timer {
        id: step; interval: 30
        onTriggered: {
            if (ex.n >= ex.jobs.length) {
                const g = ex.item.geometry()
                console.log("GEOM " + JSON.stringify({ W: g.W, H: g.H, dpr: ex.item.contentItem.Window.devicePixelRatio,
                                                       spreadStart: Math.round(g.spreadStart * 100) / 100,
                                                       loaderX: g.loaderX, loaderY: g.loaderY, loaderW: g.loaderW }))
                Qt.quit(); return
            }
            const o = ex.jobs[ex.n][2]
            for (const k in o) ex.item[k] = o[k]
            settle.start()
        }
    }
    Timer {
        id: settle; interval: 50
        onTriggered: (ex.jobs[ex.n][1] ? ex.item.lumaItem : ex.item.contentItem).grabToImage(r => {
            r.saveToFile(ex.out + "/" + ex.jobs[ex.n][0] + ".png")
            ex.n++
            step.start()
        })
    }
}
