"""Hot corner: push the pointer into the top-right corner of the screen and the control panel opens.

Runs once at login (`sasy-corner`). It is a 4 x 4 px see-through spot in that corner; it does nothing
while a window is fullscreen (games and videos must not pop the panel), and nothing is polled.
"""
import json
import os
import subprocess

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk  # noqa: E402

from sasy import ui  # noqa: E402

PANEL = os.path.expanduser("~/.local/bin/sasy-panel")
DWELL_MS = 120   # a pointer that only brushes past the corner does not open it


def fullscreen():
    try:
        out = subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True, text=True, timeout=1).stdout
        return json.loads(out or "{}").get("fullscreen", 0) == 2
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return False


class Corner:
    def __init__(self):
        self.win = ui.layer_window("sasy-corner", "overlay", ("top", "right"))
        from gi.repository import GtkLayerShell
        GtkLayerShell.set_exclusive_zone(self.win, -1)
        spot = Gtk.EventBox()
        spot.set_size_request(4, 4)
        spot.connect("enter-notify-event", self.on_enter)
        spot.connect("leave-notify-event", self.on_leave)
        spot.connect("button-press-event", lambda *_: self.open())
        self.win.add(spot)
        self.timer = 0
        self.win.show_all()

    def on_enter(self, *_):
        if not self.timer:
            self.timer = GLib.timeout_add(DWELL_MS, self.open)

    def on_leave(self, *_):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0

    def open(self):
        self.timer = 0
        if not fullscreen() and not ui.is_running("sasy-panel"):
            subprocess.Popen([PANEL], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return False


def main():
    if ui.already_running("sasy-corner"):
        return
    Corner()
    Gtk.main()
