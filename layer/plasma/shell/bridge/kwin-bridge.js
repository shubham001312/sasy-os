// Sasy bridge, KWin side. Loaded by bridge.py (not installed as a KWin package).
// Plasma does not tell Quickshell about workspaces or windows, so this script sends a small JSON
// state to bridge.py over D-Bus whenever windows or the workspace change.
function isApp(c) { return c.normalWindow && !c.skipTaskbar; }
// Sasy's own app windows are drawn by Quickshell, so KWin sees them all as "org.quickshell": name them by title,
// so the dock, the bar and screen time show the right app and icon
const SASY_APPS = { "Settings": "sasy-settings" };
function appOf(c) {
    if (/quickshell/i.test(c.resourceClass || "") && SASY_APPS[c.caption]) return SASY_APPS[c.caption];
    return c.desktopFileName || c.resourceClass || "";
}
function classOf(c) {
    if (/quickshell/i.test(c.resourceClass || "") && SASY_APPS[c.caption]) return SASY_APPS[c.caption];
    return c.resourceClass || "";
}
function state() {
    const a = workspace.activeWindow;
    const desks = workspace.desktops;
    const used = {};
    const wins = [];
    for (const c of workspace.windowList()) {
        if (!isApp(c)) continue;
        for (const d of c.desktops) used[d.id] = true;
        wins.push({
            id: String(c.internalId),
            app: appOf(c),
            cls: classOf(c),
            title: c.caption,
            min: c.minimized,
            active: c === a,
            desktop: c.onAllDesktops ? 0 : desks.indexOf(c.desktops[0]) + 1
        });
    }
    return JSON.stringify({
        title: a && isApp(a) ? a.caption : "",
        app: a && isApp(a) ? (a.resourceClass || "") : "",       // bar text and screen time: unchanged (his choice)
        desktop: desks.indexOf(workspace.currentDesktop) + 1,
        count: desks.length,
        used: desks.map(d => !!used[d.id]),
        fullscreen: !!(a && a.fullScreen),
        windows: wins
    });
}
let last = "";
function send() {
    const s = state();
    if (s === last) return;
    last = s;
    callDBus("org.sasy.Bridge", "/", "org.sasy.Bridge", "Update", s);
}
function watch(c) {
    if (!c) return;
    c.captionChanged.connect(send);
    c.desktopsChanged.connect(send);
    c.fullScreenChanged.connect(send);
    c.minimizedChanged.connect(send);
}
workspace.windowList().forEach(watch);
function sasyFit(w) {
    // a window under the fixed top bar (above the usable area) moves down so it fits below the bar
    if (!w || !w.normalWindow || w.skipTaskbar || w.fullScreen || w.minimized || !w.moveable) return;
    const a = workspace.clientArea(KWin.PlacementArea, w), g = w.frameGeometry;
    if (g.y < a.y - 1) w.frameGeometry = { x: g.x, y: a.y, width: g.width, height: Math.min(g.height, a.height) };
}
workspace.windowAdded.connect(c => { watch(c); sasyFit(c); send(); });
workspace.windowRemoved.connect(send);
workspace.windowActivated.connect(send);
workspace.currentDesktopChanged.connect(send);
workspace.desktopsChanged.connect(send);
send();

// Sasy keys. Registered here (KWin's own shortcut system, live) because shortcuts given to .desktop
// files only start working after the next login. Change them in System Settings > Shortcuts > KWin.
function key(name) { return () => callDBus("org.sasy.Bridge", "/", "org.sasy.Bridge", "Key", name); }
registerShortcut("Sasy Screenshot", "Sasy: Screenshot", "Print", key("screenshot"));
registerShortcut("Sasy Screenshot 2", "Sasy: Screenshot (second key)", "Meta+Shift+S", key("screenshot"));
registerShortcut("Sasy Screenshot Full", "Sasy: Screenshot of the whole screen", "Alt+Print", key("fullshot"));
registerShortcut("Sasy Play Pause", "Sasy: Play / pause music", "Pause", key("playpause"));
// Alt+F4: close the window you are in; on the empty desktop, open the Sasy power menu
registerShortcut("Sasy Close", "Sasy: Close window, or power menu", "Alt+F4", () => {
    const w = workspace.activeWindow;
    if (w && isApp(w) && w.closeable) w.closeWindow();
    else if (w && !w.desktopWindow && /quickshell/i.test(w.resourceClass || "")) callDBus("org.sasy.Bridge", "/", "org.sasy.Bridge", "Key", "dismiss");
    else callDBus("org.sasy.Bridge", "/", "org.sasy.Bridge", "Key", "power");
});
// tapping the Windows key alone (or Alt+F1): the Sasy start menu
registerShortcut("Sasy Start", "Sasy: Start menu", "Meta", key("start"));
registerShortcut("Sasy Start 2", "Sasy: Start menu (second key)", "Alt+F1", key("start"));
registerShortcut("Sasy Control Centre", "Sasy: Control Centre", "Meta+N", key("cc"));
registerShortcut("Sasy Launchpad", "Sasy: Launchpad", "Meta+Space", key("launchpad"));
registerShortcut("Sasy Terminal", "Sasy: Terminal (kitty)", "Meta+Return", key("terminal"));
registerShortcut("Sasy Files", "Sasy: Files (Dolphin)", "Meta+E", key("files"));
