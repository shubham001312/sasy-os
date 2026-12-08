"""The Sasy look: neutral liquid glass, one blue for controls, Inter. Every app takes its colours and base CSS from here."""
import os

import gi

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
from gi.repository import Gio, GLib, Gtk  # noqa: E402

THEME_FILE = os.path.join(os.path.expanduser("~"), ".config", "sasy", "theme")

COLORS = {
    "dark": dict(
        fg="#ffffff", mut="rgba(255,255,255,0.62)", dim="rgba(255,255,255,0.28)",
        glass="rgba(28,30,38,0.40)",        # see-through surfaces that Hyprland blurs (layer-shell)
        solid="#12141f", raised="#1b1e2c",  # normal app windows: page and cards
        chip="rgba(255,255,255,0.10)", chip_hi="rgba(255,255,255,0.18)",
        line="rgba(255,255,255,0.18)", hi="rgba(255,255,255,0.38)", edge="rgba(0,0,0,0.45)",
        accent="#0a84ff", accent_text="#6cb6ff", ink="#ffffff", ok="#7de3c3", warn="#ff8fa3", danger="#e5484d"),
    "light": dict(
        fg="#14161f", mut="rgba(20,22,31,0.62)", dim="rgba(20,22,31,0.24)",
        glass="rgba(255,255,255,0.46)",
        solid="#f3f4f8", raised="#ffffff",
        chip="rgba(20,22,31,0.07)", chip_hi="rgba(20,22,31,0.13)",
        line="rgba(20,22,31,0.13)", hi="rgba(255,255,255,0.95)", edge="rgba(20,22,31,0.28)",
        accent="#007aff", accent_text="#0062cc", ink="#ffffff", ok="#0b6b4f", warn="#b3261e", danger="#c62f35"),
}

# Shared classes. Add your own CSS after this; use %(name)s for the colours above.
BASE_CSS = """
* { font-family: "Inter", "JetBrainsMono Nerd Font", sans-serif; font-size: 13px; }
.sasy-clear { background: transparent; }
.sasy-app { background: %(solid)s; color: %(fg)s; }
.glass { background: %(glass)s; border: 1px solid %(line)s; border-radius: 24px; color: %(fg)s;
         box-shadow: inset 0 1px 0 %(hi)s; }
.card { background: %(raised)s; border: 1px solid %(line)s; border-radius: 16px; padding: 14px 16px; }
.glass .card { background: %(chip)s; }
.title { font-size: 22px; font-weight: 700; color: %(fg)s; }
.heading { font-size: 14px; font-weight: 700; color: %(fg)s; }
.hint { color: %(mut)s; }
.cap { background: %(chip)s; border: 1px solid %(line)s; border-bottom: 2px solid %(edge)s; border-radius: 7px;
       padding: 2px 7px; font-size: 12px; font-weight: 600; }
label { color: %(fg)s; }
button { background-image: none; background: %(chip)s; color: %(fg)s; border: 1px solid %(line)s;
         border-radius: 12px; padding: 7px 14px; box-shadow: none; text-shadow: none;
         transition: background 0.15s, color 0.15s; }
button:hover { background: %(chip_hi)s; }
button.primary { background: %(accent)s; color: %(ink)s; border-color: transparent; font-weight: 600; }
button.primary:hover { background: shade(%(accent)s, 1.08); }
button.danger:hover { background: %(danger)s; color: #ffffff; }
button.flat { background: transparent; border-color: transparent; }
button.flat:hover { background: %(chip)s; }
button:focus, entry:focus { border-color: %(accent)s; }
button:disabled { opacity: 0.45; }
entry, textview, textview text { background: %(chip)s; color: %(fg)s; caret-color: %(accent)s; }
entry { border: 1px solid %(line)s; border-radius: 12px; padding: 7px 12px; box-shadow: none; }
textview { border-radius: 12px; }
selection { background: alpha(%(accent)s, 0.35); color: %(fg)s; }
switch { background: %(chip_hi)s; border: none; border-radius: 14px; min-width: 44px; min-height: 24px; }
switch:checked { background: %(accent)s; }
switch slider { background: #ffffff; border: 1px solid rgba(0,0,0,0.16); border-radius: 12px; min-width: 20px; min-height: 20px; margin: 2px;
                box-shadow: 0 1px 3px rgba(0,0,0,0.3); }
switch image { color: transparent; }
scale trough { background: %(chip_hi)s; border: none; border-radius: 4px; min-height: 6px; }
scale highlight { background: %(accent)s; border: none; border-radius: 4px; }
scale slider { background: #ffffff; border: 1px solid rgba(0,0,0,0.16); border-radius: 9px; min-width: 18px; min-height: 18px; margin: -6px;
               box-shadow: 0 1px 4px rgba(0,0,0,0.35); }
scrollbar { background: transparent; }
scrollbar slider { background: %(dim)s; border-radius: 4px; min-width: 6px; min-height: 6px; }
list, row, viewport, scrolledwindow, stack { background: transparent; }
row { border-radius: 12px; padding: 6px 10px; color: %(fg)s; }
row:hover { background: %(chip)s; }
row:selected { background: alpha(%(accent)s, 0.22); }
tooltip { background: rgba(14,16,26,0.94); border-radius: 10px; }
tooltip label { color: #ffffff; }
"""


def theme():
    """'dark' or 'light' (what ~/.config/sasy/theme says)."""
    try:
        return "light" if "light" in open(THEME_FILE).read() else "dark"
    except OSError:
        return "dark"


def colors():
    return COLORS[theme()]


_provider = None
_extra = ""
_monitor = None


def use_css(extra=""):
    """Load the shared look plus your app's own CSS. Reloads by itself when the theme changes."""
    global _provider, _extra, _monitor
    from gi.repository import Gdk
    _extra = extra
    if _provider is None:
        _provider = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), _provider,
                                                 Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        _monitor = Gio.File.new_for_path(THEME_FILE).monitor_file(Gio.FileMonitorFlags.NONE, None)
        _monitor.connect("changed", lambda *_: GLib.timeout_add(120, _load) and None)
    _load()


def _load():
    c = colors()
    extra = _extra
    for key, value in c.items():       # only %(name)s is filled in, so a plain 50% in an app's CSS is safe
        extra = extra.replace("%%(%s)s" % key, value)
    _provider.load_from_data(((BASE_CSS % c) + extra).encode())
    return False


def add_class(widget, *names):
    for n in names:
        widget.get_style_context().add_class(n)
    return widget


def label(text, *classes, xalign=0, wrap=False):
    w = Gtk.Label(label=text, xalign=xalign)
    if wrap:
        w.set_line_wrap(True)
    return add_class(w, *classes)


def layer_window(namespace, layer="overlay", anchors=(), margins=None, keyboard="none", exclusive=False):
    """A see-through layer-shell surface (panel, widget, overlay).

    layer: background | bottom | top | overlay.  anchors: any of top, bottom, left, right (none = centred).
    keyboard: none | on_demand | exclusive.  exclusive=True reserves screen space (like a bar).
    Hyprland only blurs a namespace that has a layer rule; ask for one in your report.
    """
    gi.require_version("GtkLayerShell", "0.1")
    from gi.repository import GtkLayerShell as L
    win = Gtk.Window()
    L.init_for_window(win)
    L.set_namespace(win, namespace)
    L.set_layer(win, getattr(L.Layer, layer.upper()))
    for edge in anchors:
        L.set_anchor(win, getattr(L.Edge, edge.upper()), True)
    for edge, px in (margins or {}).items():
        L.set_margin(win, getattr(L.Edge, edge.upper()), px)
    L.set_keyboard_mode(win, getattr(L.KeyboardMode, keyboard.upper()))
    if exclusive:
        L.auto_exclusive_zone_enable(win)
    win.set_app_paintable(True)
    visual = win.get_screen().get_rgba_visual()
    if visual:
        win.set_visual(visual)
    add_class(win, "sasy-clear")
    return win


def app_window(title, app_id, width=900, height=620):
    """A normal app window (settings, notes, calculator). app_id becomes the window class in Hyprland."""
    GLib.set_prgname(app_id)
    win = Gtk.Window(title=title)
    win.set_default_size(width, height)
    win.set_wmclass(app_id, app_id)
    add_class(win, "sasy-app")
    return win


def _pidfile(name):
    return os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), name + ".pid")


def is_running(name):
    """True if a program that wrote its pid with already_running() / single_instance() is still alive."""
    try:
        pid = int(open(_pidfile(name)).read().strip())
        return pid != os.getpid() and name.encode() in open("/proc/%d/cmdline" % pid, "rb").read()
    except (OSError, ValueError):
        return False


def already_running(name):
    """For programs that run once per login (dock, strip, corner): True if one is already up (then just exit)."""
    if is_running(name):
        return True
    with open(_pidfile(name), "w") as f:
        f.write(str(os.getpid()))
    return False


def single_instance(name):
    """For toggle-style surfaces: if one is already open, close it and return True (then just exit)."""
    import signal
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), name + ".pid")
    try:
        pid = int(open(path).read().strip())
        if name.encode() in open("/proc/%d/cmdline" % pid, "rb").read():
            os.kill(pid, signal.SIGTERM)
            return True
    except (OSError, ValueError):
        pass
    with open(path, "w") as f:
        f.write(str(os.getpid()))
    signal.signal(signal.SIGTERM, lambda *_: Gtk.main_quit())
    GLib.timeout_add(200, lambda: True)
    return False
