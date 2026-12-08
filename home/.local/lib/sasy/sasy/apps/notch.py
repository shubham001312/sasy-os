"""Notch: a small dark pill at the top centre of the screen that shows what is playing.

Collapsed it shows the cover and a moving equaliser while music plays (and is a short empty pill
otherwise). Point at it and it grows a little; click it and it drops down into a player with the
title, artist, a progress line and previous / play / next. It folds back up when the pointer leaves.

Runs once at login (`sasy-notch`). Track changes come from `playerctl --follow` (no polling); the
position is read once a second only while it is open and playing. Hidden while a window is fullscreen.
"""
import json
import shutil

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gio, GLib, Gtk, Pango  # noqa: E402

from sasy import hypr, ui  # noqa: E402
from sasy.art import load_art  # noqa: E402

SEP = "\x1f"
FIELDS = ("status", "title", "artist", "mpris:artUrl", "mpris:length")
FORMAT = SEP.join("{{%s}}" % key for key in FIELDS)

IDLE_W, PLAY_W, HOVER_GROW, OPEN_W = 150, 210, 18, 400
STEP_MS = 16
LEAVE_MS = 700

CSS = """
.notch { background: rgba(8, 8, 10, 0.86); border: 1px solid rgba(255, 255, 255, 0.07); border-top: none;
         border-radius: 0 0 20px 20px; color: #f5f5f7; padding: 0 12px;
         box-shadow: inset 0 -1px rgba(255, 255, 255, 0.05); }
.notch.open { border-radius: 0 0 28px 28px; padding: 0 18px 14px 18px; }
.notch label { color: #f5f5f7; }
.notch .artist { color: rgba(245, 245, 247, 0.6); font-size: 12px; }
.notch .song { font-weight: 600; font-size: 14px; }
.notch .time { color: rgba(245, 245, 247, 0.5); font-size: 11px; font-feature-settings: "tnum"; }
.mini-cover { min-width: 22px; min-height: 22px; border-radius: 6px; background-color: rgba(255, 255, 255, 0.12);
              background-size: cover; background-position: center; }
.big-cover { min-width: 64px; min-height: 64px; border-radius: 14px; background-color: rgba(255, 255, 255, 0.10);
             background-size: cover; background-position: center; }
.eq { min-width: 3px; min-height: 4px; border-radius: 2px; background: rgba(245, 245, 247, 0.85); }
.playing .eq { animation: eq 0.9s ease-in-out infinite; }
.playing .eq.b { animation-duration: 0.7s; }
.playing .eq.c { animation-duration: 1.1s; }
@keyframes eq { 0% { min-height: 4px; } 50% { min-height: 14px; } 100% { min-height: 4px; } }
.notch button { background: transparent; border: none; box-shadow: none; color: #f5f5f7; padding: 0;
                min-width: 38px; min-height: 38px; border-radius: 19px; }
.notch button:hover { background: rgba(255, 255, 255, 0.10); }
.notch button.big { min-width: 44px; min-height: 44px; border-radius: 22px; }
.notch progressbar trough { min-height: 4px; border: none; border-radius: 2px; background: rgba(255, 255, 255, 0.16); }
.notch progressbar progress { min-height: 4px; border: none; border-radius: 2px; background: #f5f5f7; }
"""


def clock(us):
    s = max(0, int(us // 1_000_000))
    return "%d:%02d" % (s // 60, s % 60)


def glyph(name, size=16):
    img = Gtk.Image.new_from_icon_name(name, Gtk.IconSize.MENU)
    img.set_pixel_size(size)
    return img


class Notch:
    def __init__(self):
        ui.use_css(CSS)
        self.win = ui.layer_window("sasy-notch", "overlay", ("top",))
        from gi.repository import GtkLayerShell
        GtkLayerShell.set_exclusive_zone(self.win, -1)   # touch the very top edge, not below the bar
        self.media = None      # dict of the playing track, or None
        self.art_url = None
        self.opened = False
        self.hovered = False
        self.width = IDLE_W
        self.anim = 0
        self.leave_timer = 0
        self.tick = 0
        self.position = 0

        self.box = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "notch")
        self.box.pack_start(self.build_bar(), False, False, 0)
        self.drop = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_DOWN, transition_duration=220)
        self.drop.add(self.build_player())
        self.box.pack_start(self.drop, False, False, 0)

        events = Gtk.EventBox()
        events.add(self.box)
        events.connect("enter-notify-event", self.on_enter)
        events.connect("leave-notify-event", self.on_leave)
        events.connect("button-press-event", self.on_click)
        self.win.add(events)
        self.box.set_size_request(self.width, 34)
        self.win.show_all()
        self.render()

        self.follow()
        hypr.listen(self.on_event)    # None without Hyprland: then the notch just never hides

    def on_event(self, name, _data):
        if name in ("fullscreen", "activewindowv2", "closewindow", "workspace"):
            self.check_fullscreen()

    # ---- layout

    def cover(self, cls):
        css = Gtk.CssProvider()
        box = ui.add_class(Gtk.Box(), cls)
        box.get_style_context().add_provider(css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1)
        return box, css

    def build_bar(self):
        bar = Gtk.Box(spacing=8)
        bar.set_size_request(-1, 34)
        self.mini, self.mini_css = self.cover("mini-cover")
        self.mini.set_valign(Gtk.Align.CENTER)
        bar.pack_start(self.mini, False, False, 0)
        self.eq = Gtk.Box(spacing=2)
        self.eq.set_valign(Gtk.Align.CENTER)
        self.eq.set_size_request(-1, 16)
        for part in ("a", "b", "c", "b"):
            bar_ = ui.add_class(Gtk.Box(), "eq", part)
            bar_.set_valign(Gtk.Align.END)
            self.eq.pack_start(bar_, False, False, 0)
        bar.pack_end(self.eq, False, False, 0)
        return bar

    def build_player(self):
        top = Gtk.Box(spacing=14)
        self.big, self.big_css = self.cover("big-cover")
        top.pack_start(self.big, False, False, 0)
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        text.set_valign(Gtk.Align.CENTER)
        self.song = ui.label("", "song")
        self.artist = ui.label("", "artist")
        for lab in (self.song, self.artist):
            lab.set_ellipsize(Pango.EllipsizeMode.END)
            lab.set_max_width_chars(28)
            text.pack_start(lab, False, False, 0)
        top.pack_start(text, True, True, 0)

        self.progress = Gtk.ProgressBar()
        times = Gtk.Box()
        self.at = ui.label("0:00", "time")
        self.left = ui.label("", "time", xalign=1)
        times.pack_start(self.at, False, False, 0)
        times.pack_end(self.left, False, False, 0)

        keys = Gtk.Box(spacing=18)
        keys.set_halign(Gtk.Align.CENTER)
        self.play_icon = glyph("media-playback-start-symbolic", 22)
        for icon_name, tip, command, cls in (("media-skip-backward-symbolic", "Previous", "previous", ""),
                                             (None, "Play or pause", "play-pause", "big"),
                                             ("media-skip-forward-symbolic", "Next", "next", "")):
            button = Gtk.Button()
            if cls:
                ui.add_class(button, cls)
            button.add(glyph(icon_name, 18) if icon_name else self.play_icon)
            button.set_tooltip_text(tip)
            button.connect("clicked", lambda _b, c=command: self.command(c))
            keys.pack_start(button, False, False, 0)

        self.empty = ui.label("Nothing is playing", "artist", xalign=0.5)
        self.empty.set_no_show_all(True)

        player = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        player.set_margin_top(10)
        self.full = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        for part in (top, self.progress, times, keys):
            self.full.pack_start(part, False, False, 0)
        player.pack_start(self.full, False, False, 0)
        player.pack_start(self.empty, False, False, 0)
        return player

    # ---- size: the width is animated by hand (GTK 3 cannot animate a size), the height by the revealer

    def target(self):
        if self.opened:
            return OPEN_W
        base = PLAY_W if self.media else IDLE_W
        return base + (HOVER_GROW if self.hovered else 0)

    def resize(self):
        if not self.anim:
            self.anim = GLib.timeout_add(STEP_MS, self.step)

    def step(self):
        goal = self.target()
        gap = goal - self.width
        self.width = goal if abs(gap) < 2 else self.width + gap * 0.35   # ease out
        self.box.set_size_request(int(self.width), 34)
        if self.width == goal:
            self.anim = 0
            return False
        return True

    # ---- pointer

    def on_enter(self, *_):
        if self.leave_timer:
            GLib.source_remove(self.leave_timer)
            self.leave_timer = 0
        self.hovered = True
        self.resize()

    def on_leave(self, _w, event):
        from gi.repository import Gdk
        if event.detail == Gdk.NotifyType.INFERIOR:   # moved onto a button inside: still in
            return
        self.hovered = False
        if self.leave_timer:
            GLib.source_remove(self.leave_timer)
            self.leave_timer = 0
        if self.opened:
            self.leave_timer = GLib.timeout_add(LEAVE_MS, self.fold)
        self.resize()

    def on_click(self, _w, event):
        if event.button == 1 and not self.opened:
            self.open(True)
        elif event.button == 1:
            self.fold()
        return False

    def fold(self):
        self.leave_timer = 0
        self.open(False)
        return False

    def open(self, yes):
        self.opened = yes
        ctx = self.box.get_style_context()
        (ctx.add_class if yes else ctx.remove_class)("open")
        self.drop.set_reveal_child(yes)
        self.mini.set_visible(bool(self.media) and not yes)
        self.resize()
        self.track_position()

    # ---- what is playing

    def follow(self):
        if not shutil.which("playerctl"):
            return
        self.proc = Gio.Subprocess.new(["playerctl", "--follow", "metadata", "--format", FORMAT],
                                       Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
        self.lines = Gio.DataInputStream.new(self.proc.get_stdout_pipe())
        self.lines.read_line_async(GLib.PRIORITY_DEFAULT, None, self.on_line)

    def on_line(self, stream, result):
        try:
            line, _len = stream.read_line_finish_utf8(result)
        except GLib.Error:
            line = None
        if line is None:               # playerctl ended: start it again in a moment
            GLib.timeout_add_seconds(3, lambda: self.follow() and False)
            return
        parts = line.split(SEP)
        if len(parts) == len(FIELDS) and parts[0] in ("Playing", "Paused") and (parts[1] or parts[2]):
            status, title, artist, art, length = parts
            try:
                length = int(length or 0)
            except ValueError:
                length = 0
            self.media = {"status": status, "title": title, "artist": artist, "art": art, "length": length}
        else:
            self.media = None
        self.render()
        stream.read_line_async(GLib.PRIORITY_DEFAULT, None, self.on_line)

    def render(self):
        media = self.media
        playing = bool(media) and media["status"] == "Playing"
        ctx = self.box.get_style_context()
        (ctx.add_class if playing else ctx.remove_class)("playing")
        self.mini.set_visible(bool(media) and not self.opened)
        self.eq.set_visible(bool(media))
        self.full.set_visible(bool(media))
        self.empty.set_visible(not media)
        if media:
            self.song.set_text(media["title"] or "Unknown track")
            self.artist.set_text(media["artist"] or "")
            self.play_icon.set_from_icon_name(
                "media-playback-pause-symbolic" if playing else "media-playback-start-symbolic", Gtk.IconSize.MENU)
            self.play_icon.set_pixel_size(22)
            if media["art"] != self.art_url:
                self.art_url = media["art"]
                for css in (self.mini_css, self.big_css):
                    css.load_from_data(b"")
                if self.art_url:
                    load_art(self.art_url, self.on_art)
        self.resize()
        self.track_position()

    def on_art(self, url, path):
        if url == self.art_url and path:
            quoted = path.replace("\\", "\\\\").replace('"', '\\"')
            self.mini_css.load_from_data(('.mini-cover { background-image: url("%s"); }' % quoted).encode())
            self.big_css.load_from_data(('.big-cover { background-image: url("%s"); }' % quoted).encode())
        return False

    def track_position(self):
        want = self.opened and bool(self.media)
        if want and not self.tick:
            self.read_position()
            self.tick = GLib.timeout_add(1000, self.read_position)
        elif not want and self.tick:
            GLib.source_remove(self.tick)
            self.tick = 0

    def read_position(self):
        proc = Gio.Subprocess.new(["playerctl", "metadata", "--format", "{{position}}"],
                                  Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
        proc.communicate_utf8_async(None, None, self.on_position)
        return True

    def on_position(self, proc, result):
        try:
            _ok, out, _err = proc.communicate_utf8_finish(result)
            self.position = int((out or "0").strip() or 0)
        except (GLib.Error, ValueError):
            return
        length = (self.media or {}).get("length", 0)
        self.progress.set_visible(length > 0)
        self.progress.set_fraction(min(1.0, self.position / length) if length else 0)
        self.at.set_text(clock(self.position))
        self.left.set_text("-" + clock(max(0, length - self.position)) if length else "")

    def command(self, command):
        Gio.Subprocess.new(["playerctl", command], Gio.SubprocessFlags.STDERR_SILENCE)

    # ---- fullscreen: get out of the way

    def check_fullscreen(self):
        proc = Gio.Subprocess.new(["hyprctl", "activewindow", "-j"],
                                  Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
        proc.communicate_utf8_async(None, None, self.on_active)

    def on_active(self, proc, result):
        try:
            _ok, out, _err = proc.communicate_utf8_finish(result)
            full = json.loads(out or "{}").get("fullscreen", 0) == 2
        except (GLib.Error, ValueError):
            full = False
        self.win.set_visible(not full)


def main():
    import os
    import signal
    import sys
    if sys.argv[1:] == ["toggle"]:      # `sasy-notch toggle` opens or folds the running notch (a key can call it)
        try:
            pid = int(open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-notch.pid")).read())
            if ui.is_running("sasy-notch"):
                os.kill(pid, signal.SIGUSR1)
        except (OSError, ValueError):
            pass
        return
    if ui.already_running("sasy-notch"):
        return
    notch = Notch()
    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, lambda: notch.open(not notch.opened) or True)
    Gtk.main()
