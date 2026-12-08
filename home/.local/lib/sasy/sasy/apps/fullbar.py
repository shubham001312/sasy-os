"""Fullscreen strip: when a window goes fullscreen the bar and dock are covered, so a thin pill
with minimise, leave fullscreen and close sits at the top-right corner. Faint until you point at it.

Runs once at login (`sasy-fullbar`). It only wakes on Hyprland events; no timers, no polling.
"""
import os
import signal

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk  # noqa: E402

from sasy import hypr, ui  # noqa: E402

CSS = """
.strip { background: %(glass)s; border: 1px solid %(line)s; border-radius: 13px; padding: 3px;
         box-shadow: inset 0 1px 0 %(edge)s; }
.strip button { min-width: 26px; min-height: 20px; padding: 0; border-radius: 10px;
                background: transparent; border: none; box-shadow: none; color: %(mut)s; }
.strip button:hover { background: %(chip_hi)s; color: %(fg)s; }
.strip button.close:hover { background: %(danger)s; color: #ffffff; }
.strip button label { font-family: "JetBrainsMono Nerd Font"; font-size: 12px; }
"""

MIN = 'hl.dsp.window.move({ workspace = "special:min", follow = false })'
LEAVE = 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })'
CLOSE = "hl.dsp.window.close()"


class Strip:
    def __init__(self):
        ui.use_css(CSS)
        self.win = ui.layer_window("sasy-fullbar", "overlay", ("top", "right"), {"top": 6, "right": 8})
        gi.require_version("GtkLayerShell", "0.1")
        from gi.repository import GtkLayerShell
        GtkLayerShell.set_exclusive_zone(self.win, -1)  # sit at the very top, not below the (hidden) bar
        box = ui.add_class(Gtk.Box(spacing=2), "strip")
        for icon, tip, expr, cls in (("\U000F05B0", "Minimise", MIN, "min"),
                                     ("\U000F0294", "Leave fullscreen", LEAVE, "leave"),
                                     ("\U000F05AD", "Close", CLOSE, "close")):
            button = ui.add_class(Gtk.Button(label=icon), cls)
            button.set_tooltip_text(tip)
            button.set_can_focus(False)
            button.connect("clicked", self.act, expr)
            box.pack_start(button, False, False, 0)
        events = Gtk.EventBox()
        events.add(box)
        events.connect("enter-notify-event", lambda *_: self.win.set_opacity(1.0))
        events.connect("leave-notify-event", lambda *_: self.win.set_opacity(0.6))
        self.win.add(events)
        self.win.set_opacity(0.6)
        self.address = None
        self.check()
        if hypr.listen(self.on_event) is None:
            GLib.timeout_add_seconds(3, lambda: Gtk.main_quit() or False)

    def act(self, _button, expr):
        if self.address:  # aim at the fullscreen window, not whatever the click focused
            hypr.dispatch('hl.dsp.focus({ window = "address:%s" })' % self.address)
        hypr.dispatch(expr)

    def on_event(self, name, _data):
        if name in ("fullscreen", "activewindowv2", "closewindow", "workspace", "movewindowv2"):
            self.check()

    def check(self):
        active = hypr.query("activewindow")
        # Hyprland reports 2 for real fullscreen, 1 for maximised (bar still visible then)
        full = isinstance(active, dict) and active.get("fullscreen") == 2
        self.address = active.get("address") if full else None
        if full and not self.win.get_visible():
            self.win.set_opacity(0.6)
            self.win.show_all()
        elif not full and self.win.get_visible():
            self.win.hide()


def already_running():
    """True if another strip is running (this one then just leaves)."""
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-fullbar.pid")
    try:
        pid = int(open(path).read().strip())
        if pid != os.getpid() and b"sasy-fullbar" in open("/proc/%d/cmdline" % pid, "rb").read():
            return True
    except (OSError, ValueError):
        pass
    with open(path, "w") as f:
        f.write(str(os.getpid()))
    return False


def main():
    if already_running():
        return
    signal.signal(signal.SIGTERM, lambda *_: Gtk.main_quit())
    GLib.timeout_add(500, lambda: True)  # lets Python notice the signal while GTK is idle
    Strip()
    Gtk.main()
