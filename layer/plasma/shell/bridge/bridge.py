#!/usr/bin/env python3
# Sasy bridge, shell side. Started by the Sasy bar (Quickshell Process); prints one JSON line per change.
# 1. owns org.sasy.Bridge on the session bus and receives Update(json) from kwin-bridge.js
# 2. (re)loads kwin-bridge.js into KWin through KWin's Scripting D-Bus API, so it always sends a fresh state
# 3. reads commands on stdin from the Sasy bar/dock and runs them in KWin as tiny one-shot scripts:
#      focus <id> | toggle <id> (dock click: show / minimise) | desktop <n> | close <id>
# 4. thumb <id>: a small picture of that window (KWin ScreenShot2) for the dock's hover preview,
#    saved in $XDG_RUNTIME_DIR/sasy-thumbs (memory, not disk); prints {"thumb": id, "path": file}
# Ends by itself when the bar goes away (stdin closes).
import os, re, sys, itertools, threading, json, time
from gi.repository import Gio, GLib

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "kwin-bridge.js")
NAME = "sasy-bridge"
XML = """<node><interface name="org.sasy.Bridge">
<method name="Update"><arg direction="in" type="s"/></method>
<method name="Key"><arg direction="in" type="s"/></method>
<method name="Moved"><arg direction="in" type="s"/></method>
<method name="Start"/>
</interface></node>"""

loop = GLib.MainLoop()

def out(line):
    try:
        sys.stdout.write(line + "\n"); sys.stdout.flush()
    except BrokenPipeError:
        loop.quit()

# ---- screen time (Digital Wellbeing): which app is in front, counted in 30 s steps while the screen is unlocked.
# Kept on this laptop only: ~/.local/share/sasy/screentime/<day>.json = {"app": seconds}. Nothing is sent anywhere.
ST_DIR = os.path.join(os.path.expanduser("~"), ".local", "share", "sasy", "screentime")
st = {"app": "", "day": "", "data": {}, "dirty": 0}

def note_app(state_json):
    try:
        d = json.loads(state_json)
        st["app"] = (d.get("app") or "").lower() if d.get("title") else ""
    except ValueError:
        pass

def st_load(day):
    try:
        with open(os.path.join(ST_DIR, day + ".json")) as f:
            data = json.load(f)
            return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}

def st_save():
    if not st["day"]:
        return
    try:
        os.makedirs(ST_DIR, mode=0o700, exist_ok=True)
        tmp = os.path.join(ST_DIR, ".tmp")
        with open(tmp, "w") as f:
            json.dump(st["data"], f)
        os.replace(tmp, os.path.join(ST_DIR, st["day"] + ".json"))
        st["dirty"] = 0
    except OSError:
        pass

def locked():
    try:
        b = Gio.bus_get_sync(Gio.BusType.SESSION)
        r = b.call_sync("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "GetActive",
                        None, GLib.VariantType("(b)"), 0, 1000, None)
        return bool(r[0])
    except GLib.Error:
        return False

def st_tick():
    day = time.strftime("%Y-%m-%d")
    if day != st["day"]:
        st_save()
        st["day"] = day; st["data"] = st_load(day)
    if st["app"] and not locked():
        st["data"][st["app"]] = st["data"].get(st["app"], 0) + 30
        st["dirty"] += 1
    if st["dirty"] >= 4:            # write every 2 minutes of use
        st_save()
    return True

def on_call(conn, sender, path, iface, method, params, inv):
    if method == "Update":
        out(params[0])
        note_app(params[0])
    elif method == "Start":            # tapping the Windows key (kwinrc ModifierOnlyShortcuts)
        out('{"key": "start"}')
    elif method == "Moved":                  # windows the "fit" script pushed below the bar: remember where they were
        try:
            for m in json.loads(params[0]):
                moved.setdefault(str(m["id"]), m)          # keep the first (original) place
        except (ValueError, KeyError, TypeError):
            pass
    elif method == "Key" and params[0] in ("screenshot", "fullshot", "cc", "launchpad", "terminal", "files", "playpause", "power", "start", "dismiss"):
        out('{"key": "%s"}' % params[0])
    inv.return_value(None)

def kwin(bus, path, iface, method, args, rtype):
    return bus.call_sync("org.kde.KWin", path, iface, method, args, rtype, 0, 3000, None)

def load_script(bus):
    try:
        kwin(bus, "/Scripting", "org.kde.kwin.Scripting", "unloadScript", GLib.Variant("(s)", (NAME,)), None)
    except GLib.Error:
        pass
    sid = kwin(bus, "/Scripting", "org.kde.kwin.Scripting", "loadScript",
               GLib.Variant("(ss)", (SCRIPT, NAME)), GLib.VariantType("(i)"))[0]
    for path in (f"/Scripting/Script{sid}", f"/{sid}"):
        try:
            kwin(bus, path, "org.kde.kwin.Script", "run", None, None)
            return
        except GLib.Error:
            continue
    out('{"error":"could not start the KWin bridge script"}')

def on_acquired(bus, name):
    for iface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        bus.register_object("/", iface, on_call, None, None)
    load_script(bus)

def on_lost(bus, name):
    out('{"error":"org.sasy.Bridge is already taken"}')
    loop.quit()

ID = re.compile(r"^\{?[0-9a-fA-F-]{8,40}\}?$")
FIND = 'const w = workspace.windowList().find(c => String(c.internalId) === "%s");'
ACTIONS = {
    "focus": FIND + ' if (w) { w.minimized = false; workspace.activeWindow = w; }',
    "toggle": FIND + ' if (w) { if (w === workspace.activeWindow && !w.minimized) w.minimized = true;'
                     ' else { w.minimized = false; workspace.activeWindow = w; } }',
    "close": FIND + ' if (w) w.closeWindow();',
}
moved = {}
FIT_JS = """function sasyFit(w) {
    // a window under the fixed top bar (above the usable area) moves down so it fits below the bar
    if (!w || !w.normalWindow || w.skipTaskbar || w.fullScreen || w.minimized || !w.moveable) return;
    const a = workspace.clientArea(KWin.PlacementArea, w), g = w.frameGeometry;
    if (g.y < a.y - 1) {
        const o = { id: String(w.internalId), x: g.x, y: g.y, h: g.height, to: a.y };
        w.frameGeometry = { x: g.x, y: a.y, width: g.width, height: Math.min(g.height, a.height) };
        return o;
    }
}
"""
RUN_DIR = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-bridge")
os.makedirs(RUN_DIR, mode=0o700, exist_ok=True)
counter = itertools.count()

def run_js(code):
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    name = f"sasy-cmd-{next(counter)}"
    path = os.path.join(RUN_DIR, name + ".js")
    with open(path, "w") as f:
        f.write(code)
    try:
        sid = kwin(bus, "/Scripting", "org.kde.kwin.Scripting", "loadScript",
                   GLib.Variant("(ss)", (path, name)), GLib.VariantType("(i)"))[0]
        for p in (f"/Scripting/Script{sid}", f"/{sid}"):
            try:
                kwin(bus, p, "org.kde.kwin.Script", "run", None, None); break
            except GLib.Error:
                continue
    finally:
        def cleanup():
            try: kwin(bus, "/Scripting", "org.kde.kwin.Scripting", "unloadScript", GLib.Variant("(s)", (name,)), None)
            except GLib.Error: pass
            try: os.remove(path)
            except OSError: pass
            return False
        GLib.timeout_add(500, cleanup)

THUMBS = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-thumbs")

def thumb(wid):
    # capture one window, scale it to 320 px wide, save as PNG; runs in a thread so the bridge never waits
    try:
        import gi
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf
        bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        r, w = os.pipe()
        fdl = Gio.UnixFDList.new(); idx = fdl.append(w); os.close(w)
        buf = bytearray()
        def rd():
            with os.fdopen(r, "rb") as f:
                while (c := f.read(1 << 20)): buf.extend(c)
        t = threading.Thread(target=rd); t.start()
        res = bus.call_with_unix_fd_list_sync("org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2",
            "CaptureWindow", GLib.Variant("(sa{sv}h)", (wid, {"include-decoration": GLib.Variant("b", False),
            "native-resolution": GLib.Variant("b", False)}, idx)), None, 0, 3000, fdl, None)
        del fdl; t.join(3)
        m = res[0][0]
        W, H, stride = m["width"], m["height"], m["stride"]
        if m["format"] not in (16, 17, 18) or len(buf) < stride * H:   # RGBA-like formats only
            return
        pb = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(bytes(buf)), GdkPixbuf.Colorspace.RGB, True, 8, W, H, stride)
        tw = 320; th = max(1, round(H * tw / W))
        small = pb.scale_simple(tw, th, GdkPixbuf.InterpType.BILINEAR)
        os.makedirs(THUMBS, mode=0o700, exist_ok=True)
        path = os.path.join(THUMBS, "%s-%d.png" % (wid.strip("{}"), int(time.time() * 1000)))
        for old in os.listdir(THUMBS):                       # keep one picture per window
            if old.startswith(wid.strip("{}")):
                os.remove(os.path.join(THUMBS, old))
        small.savev(path, "png", [], [])
        GLib.idle_add(out, json.dumps({"thumb": wid, "path": path}))
    except Exception as e:
        GLib.idle_add(out, json.dumps({"thumbError": wid, "why": str(e)[:120]}))

def command(line):
    parts = line.split()
    if len(parts) != 2:
        return
    cmd, arg = parts
    if cmd in ACTIONS and ID.match(arg):
        run_js(ACTIONS[cmd] % arg)
    elif cmd == "thumb" and ID.match(arg):
        threading.Thread(target=thumb, args=(arg,), daemon=True).start()
    elif cmd == "fit" and arg == "all":       # the bar is shown: windows under it move below it
        run_js(FIT_JS + """
const moved = [];
workspace.windowList().forEach(w => { const o = sasyFit(w); if (o) moved.push(o); });
if (moved.length) callDBus("org.sasy.Bridge", "/", "org.sasy.Bridge", "Moved", JSON.stringify(moved));""")
    elif cmd == "fit" and arg == "undo":      # the bar hid again: put those windows back (unless you moved them since)
        if moved:
            run_js("const back = %s;" % json.dumps(list(moved.values())) + """
workspace.windowList().forEach(w => {
    const m = back.find(b => b.id === String(w.internalId));
    if (!m || w.fullScreen || w.minimized) return;
    const g = w.frameGeometry;
    if (Math.abs(g.y - m.to) < 3 && Math.abs(g.x - m.x) < 3) w.frameGeometry = { x: g.x, y: m.y, width: g.width, height: m.h };
});""")
            moved.clear()
    elif cmd == "desktop" and arg.isdigit():
        run_js("const d = workspace.desktops[%d]; if (d) workspace.currentDesktop = d;" % (int(arg) - 1))

_pending = b""

def on_stdin(ch, cond):
    if cond & (GLib.IO_HUP | GLib.IO_ERR):
        loop.quit(); return False
    # read what is there and handle every complete line (a buffered readline() held bursts back)
    global _pending
    data = os.read(sys.stdin.fileno(), 65536)
    if not data:
        loop.quit(); return False
    _pending += data
    while b"\n" in _pending:
        line, _pending = _pending.split(b"\n", 1)
        try:
            command(line.decode("utf-8", "replace").strip())
        except Exception as e:
            out('{"error":%s}' % repr(str(e)).replace("'", '"'))
    return True

Gio.bus_own_name(Gio.BusType.SESSION, "org.sasy.Bridge", Gio.BusNameOwnerFlags.REPLACE | Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT,
                 None, on_acquired, on_lost)
# commands from the bar/dock; quit when the parent closes our stdin (Quickshell restarted or stopped)
GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, on_stdin)
GLib.timeout_add_seconds(30, st_tick)
loop.run()
st_save()
try:
    b = Gio.bus_get_sync(Gio.BusType.SESSION)
    kwin(b, "/Scripting", "org.kde.kwin.Scripting", "unloadScript", GLib.Variant("(s)", (NAME,)), None)
except Exception:
    pass
