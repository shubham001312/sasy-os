"""Sasy control panel: quick toggles, sliders, power profile and now playing.

It opens with the values it saw last time (~/.config/sasy/panel-cache.json), then reads the real state once.
Nothing is polled while it is open, except the track position (once a second, only while music plays).
"""
import glob
import json
import os
import pwd
import shutil
import signal
import subprocess

from sasy import netctl, store, ui
from sasy.art import load_art

from gi.repository import Gdk, Gio, GLib, Gtk, Pango  # noqa: E402

BIN = os.path.expanduser("~/.local/bin")
AWAKE_PID = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-keep-awake.pid")
SINK = "@DEFAULT_AUDIO_SINK@"
NIGHT_KELVIN = "4000"
PROFILES = (("power-saver", "Saver"), ("balanced", "Balanced"), ("performance", "Performance"))
SEP = "\x1f"
MEDIA_FORMAT = SEP.join("{{%s}}" % key for key in
                        ("status", "title", "artist", "mpris:artUrl", "position", "mpris:length"))
SEND_GAP_MS = 33
MOVES = {Gdk.KEY_Up: Gtk.DirectionType.UP, Gdk.KEY_Down: Gtk.DirectionType.DOWN,
         Gdk.KEY_Left: Gtk.DirectionType.LEFT, Gdk.KEY_Right: Gtk.DirectionType.RIGHT,
         Gdk.KEY_Tab: Gtk.DirectionType.TAB_FORWARD, Gdk.KEY_ISO_Left_Tab: Gtk.DirectionType.TAB_BACKWARD}

CSS = """
.panel { padding: 12px; border-radius: 28px; }
.panel button:focus { box-shadow: 0 0 0 2px alpha(%(accent)s, 0.7); }
.panel .card { background: alpha(%(fg)s, 0.07); border: 1px solid alpha(%(fg)s, 0.06); border-radius: 20px;
               padding: 10px 12px; box-shadow: inset 0 1px alpha(#ffffff, 0.08); }
.panel button.primary label { color: %(ink)s; }
.who { font-size: 14px; font-weight: 600; }
.small { font-size: 11px; }
.title { font-size: 12px; font-weight: 600; color: alpha(%(fg)s, 0.85); }
.panel button.round { min-width: 32px; min-height: 32px; padding: 0; border-radius: 16px;
                      background: alpha(%(fg)s, 0.08); border-color: transparent; }
.panel button.round:hover { background: alpha(%(fg)s, 0.16); }
.panel button.flat { background: transparent; }
.tile { border-radius: 14px; }
.panel .tile button { background: transparent; border-color: transparent; border-radius: 14px; padding: 4px; }
.panel .tile button:hover { background: alpha(%(fg)s, 0.06); }
.panel .tile button.more { padding: 0 4px; }
.tile button.more image { color: %(mut)s; }
.tile-icon { min-width: 30px; min-height: 30px; border-radius: 15px; background: alpha(%(fg)s, 0.12);
             transition: background 0.18s, color 0.18s; }
.tile.on .tile-icon { background: %(accent)s; color: #ffffff; }
.square .tile-icon { min-width: 36px; min-height: 36px; border-radius: 18px; }
.name { font-weight: 600; font-size: 12px; }
.slider scale { padding: 0; }
.slider scale trough { min-height: 24px; border-radius: 12px; border: none; background: alpha(%(fg)s, 0.12); }
.slider scale highlight { background: alpha(#ffffff, 0.92); border-radius: 12px; }
.slider scale slider { min-width: 24px; min-height: 24px; margin: 0; border-radius: 12px; background: #ffffff;
                       box-shadow: 0 1px 4px alpha(#000000, 0.35); border: none; }
.slider-icon { color: alpha(#000000, 0.55); }
.segments { background: alpha(%(fg)s, 0.08); border-radius: 11px; padding: 2px; }
.panel .segments button { background: transparent; border-color: transparent; border-radius: 9px;
                          padding: 5px 0; font-size: 12px; }
.panel .segments button.on { background: alpha(%(fg)s, 0.22); box-shadow: 0 1px 3px alpha(#000000, 0.25); }
.segments button.on label { font-weight: 600; }
.cover { min-width: 46px; min-height: 46px; border-radius: 10px; background-color: alpha(%(fg)s, 0.12);
         background-size: cover; background-position: center; }
.media progressbar trough { min-height: 3px; border: none; border-radius: 2px; background: alpha(%(fg)s, 0.15); }
.media progressbar progress { min-height: 3px; border: none; border-radius: 2px; background: %(fg)s; }
"""


def tool(name):
    """Path of one of our own commands in ~/.local/bin, or None when it is not installed."""
    path = os.path.join(BIN, name)
    return path if os.access(path, os.X_OK) else None


def run(argv, done=None, timeout=4):
    """Run a command without blocking the panel.

    done(text) gets what it printed, or None if it failed, is missing or took longer than `timeout` seconds
    (timeout=None waits for ever).
    """
    launcher = Gio.SubprocessLauncher.new(Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE)
    launcher.setenv("LC_ALL", "C.UTF-8", True)   # the answers are read by code, so keep them in English
    try:
        proc = launcher.spawnv(argv)
    except GLib.Error:
        if done:
            later(0, lambda: done(None))
        return
    guard = [0]

    def too_slow():
        guard[0] = 0
        proc.force_exit()
        return False

    def finished(_proc, result):
        if guard[0]:
            GLib.source_remove(guard[0])
        try:
            out = proc.communicate_utf8_finish(result)[1]
        except GLib.Error:
            out = None
        if done:
            done(out if out is not None and proc.get_successful() else None)

    if timeout:
        guard[0] = GLib.timeout_add_seconds(timeout, too_slow)
    proc.communicate_utf8_async(None, None, finished)


def start(argv):
    """Start a program that keeps running after the panel closes. Returns its pid, or 0 if it could not start."""
    try:
        pid = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, start_new_session=True).pid
    except OSError:
        return 0
    # Collect it when it ends: a dead child that nobody collects still shows up in pgrep as if it were running.
    GLib.child_watch_add(GLib.PRIORITY_DEFAULT, pid, lambda *_status: None)
    return pid


def later(ms, action):
    def once():
        action()
        return False
    GLib.timeout_add(ms, once)


def duration(minutes):
    hours, mins = divmod(int(minutes), 60)
    return "%d h %d min" % (hours, mins) if hours else "%d min" % mins


def icon(name, size=16):
    image = Gtk.Image.new_from_icon_name(name, Gtk.IconSize.MENU)
    image.set_pixel_size(size)
    return image


def clip(label):
    """Long text ends in an ellipsis instead of making the panel wider."""
    label.set_ellipsize(Pango.EllipsizeMode.END)
    label.set_max_width_chars(1)
    label.set_hexpand(True)
    return label


def icon_button(icon_name, tip, action, *classes):
    button = ui.add_class(Gtk.Button(), *classes)
    button.add(icon(icon_name))
    button.set_tooltip_text(tip)
    button.connect("clicked", lambda _b: action())
    return button


def wifi_state():
    """(on, one-line state, usable). Blocks: call it through netctl.background."""
    radio = netctl.nmcli("-t", "-f", "WIFI", "radio")
    if radio.code:
        return False, "Not available", False
    if radio.out.strip() != "enabled":
        return False, "Off", True
    for line in netctl.nmcli("-t", "-f", "TYPE,STATE,CONNECTION", "device").out.splitlines():
        fields = netctl.split_terse(line)
        if len(fields) == 3 and fields[0] == "wifi" and fields[1] == "connected":
            return True, fields[2], True
    return True, "Not connected", True


def bluetooth_state():
    """(on, one-line state, usable). Blocks: call it through netctl.background."""
    powered = netctl.parse_bt_show(netctl.bluetoothctl("show", timeout=4).out)
    if powered is None:
        return False, "Not available", False
    if not powered:
        return False, "Off", True
    names = [name for _mac, name in netctl.parse_bt_devices(netctl.bluetoothctl("devices", "Connected").out)]
    return True, names[0] if len(names) == 1 else "%d devices" % len(names) if names else "Not connected", True


def battery():
    """{'pct': 82, 'status': 'Discharging', 'minutes': 190} for the laptop battery; {} if there is none."""
    for path in sorted(glob.glob("/sys/class/power_supply/*")):
        def read(name):
            try:
                with open(os.path.join(path, name)) as f:
                    return f.read().strip()
            except OSError:
                return ""

        def number(name):
            text = read(name).lstrip("-")
            return int(text) if text.isdigit() else 0

        if read("type") != "Battery" or read("scope") == "Device":
            continue
        status = read("status")
        minutes = 0
        for now, full, rate in (("energy_now", "energy_full", "power_now"),
                                ("charge_now", "charge_full", "current_now")):
            left = {"Discharging": number(now), "Charging": number(full) - number(now)}.get(status, 0)
            if number(rate) and left > 0:
                minutes = left * 60 // number(rate)
                break
        return {"pct": number("capacity"), "status": status, "minutes": minutes}
    return {}


def battery_text(info):
    if not info:
        return "Plugged in, no battery"
    pct, minutes = "%d%%" % info["pct"], info["minutes"]
    if info["status"] == "Charging":
        return pct + (" · %s until full" % duration(minutes) if minutes else " · charging")
    if info["status"] == "Discharging":
        return pct + (" · %s left" % duration(minutes) if minutes else " · on battery")
    if info["status"] == "Full":
        return pct + " · fully charged"
    return pct + " · plugged in, not charging"


def battery_icon(info):
    if not info:
        return "ac-adapter-symbolic"
    level = min(100, max(0, (info["pct"] + 5) // 10 * 10))
    if info["status"] == "Full" or (info["status"] == "Charging" and level == 100):
        return "battery-level-100-charged-symbolic"
    return "battery-level-%d%s-symbolic" % (level, "-charging" if info["status"] == "Charging" else "")


def awake_pid():
    """pid of the keep-awake helper we started earlier (it outlives the panel), or 0."""
    try:
        with open(AWAKE_PID) as f:
            pid = int(f.read())
        with open("/proc/%d/cmdline" % pid, "rb") as f:
            return pid if b"systemd-inhibit" in f.read() else 0
    except (OSError, ValueError):
        return 0


class Sender:
    """Feeds slider values to a command: one at a time, about 30 a second at most, and the last one always lands."""

    def __init__(self, send):
        self.send = send          # send(value, done)
        self.want = None
        self.busy = False
        self.timer = 0
        self.sent_at = 0

    def idle(self):
        return self.want is None and not self.busy

    def push(self, value):
        self.want = value
        if not self.busy and not self.timer:
            wait = SEND_GAP_MS - (GLib.get_monotonic_time() - self.sent_at) // 1000
            if wait > 0:
                self.timer = GLib.timeout_add(wait, self.go)
            else:
                self.go()

    def go(self):
        self.timer = 0
        if self.want is not None:
            value, self.want = self.want, None
            self.busy = True
            self.sent_at = GLib.get_monotonic_time()
            self.send(value, self.landed)
        return False

    def landed(self, _out):
        self.busy = False
        if self.want is not None:
            self.push(self.want)

    def flush(self):
        """The panel is closing: do not lose a value that was still waiting for its turn."""
        if self.want is not None:
            self.send(self.want, None)
            self.want = None


class Tile(Gtk.Box):
    """One toggle: icon, name and a one-line state. `more` adds a small arrow button beside it."""

    def __init__(self, icon_name, name, toggle, more=None, more_tip="", square=False):
        super().__init__()
        ui.add_class(self, "tile")
        self.main = Gtk.Button()
        self.main.connect("clicked", lambda _b: toggle())
        if square:   # icon over a short name, for the row of small toggles
            ui.add_class(self, "square")
            col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=5)
            glyph = ui.add_class(icon(icon_name, 17), "tile-icon")
            glyph.set_halign(Gtk.Align.CENTER)
            col.pack_start(glyph, False, False, 0)
            col.pack_start(clip(ui.label(name, "small", xalign=0.5)), False, False, 0)
            self.state = Gtk.Label()
            self.main.add(col)
            self.pack_start(self.main, True, True, 0)
            return
        row = Gtk.Box(spacing=9)
        row.pack_start(ui.add_class(icon(icon_name, 17), "tile-icon"), False, False, 0)
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
        text.set_valign(Gtk.Align.CENTER)
        text.pack_start(clip(ui.label(name, "name")), False, False, 0)
        self.state = clip(ui.label("", "hint", "small"))
        text.pack_start(self.state, False, False, 0)
        row.pack_start(text, True, True, 0)
        self.main.add(row)
        self.pack_start(self.main, True, True, 0)
        if more:
            self.pack_start(icon_button("go-next-symbolic", more_tip, more, "more"), False, False, 0)

    def display(self, on, text, usable=True):
        context = self.get_style_context()
        (context.add_class if on else context.remove_class)("on")
        self.state.set_text(text)
        self.main.set_tooltip_text(text)
        self.main.set_sensitive(usable)


class Slider(Gtk.Box):
    """A thick pill slider with its icon inside, plus a name and the live value above it."""

    def __init__(self, icon_name, name, send, describe, floor=0, top=100, step=5):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        ui.add_class(self, "slider")
        self.describe = describe
        self.sender = Sender(send)
        head = Gtk.Box()
        head.pack_start(ui.label(name, "name"), False, False, 0)
        self.value = ui.label("", "hint", "small", xalign=1)
        head.pack_end(self.value, False, False, 0)
        self.pack_start(head, False, False, 0)
        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, floor, top, 1)
        self.scale.set_draw_value(False)
        self.scale.set_increments(step, step)
        self.moved = self.scale.connect("value-changed", self.on_moved)
        self.icon = ui.add_class(icon(icon_name), "slider-icon")
        self.icon.set_halign(Gtk.Align.START)
        self.icon.set_margin_start(7)
        over = Gtk.Overlay()
        over.add(self.scale)
        over.add_overlay(self.icon)
        over.set_overlay_pass_through(self.icon, True)
        self.pack_start(over, False, False, 0)

    def on_moved(self, scale):
        value = int(round(scale.get_value()))
        self.value.set_text(self.describe(value))
        self.sender.push(value)

    def display(self, value, text=None, usable=True, top=None):
        """Show a value that was read from the system (never fights a drag that is still being sent)."""
        self.scale.set_sensitive(usable)
        if not self.sender.idle():
            return
        self.scale.handler_block(self.moved)
        if top:
            self.scale.set_range(0, top)
        self.scale.set_value(value)
        self.scale.handler_unblock(self.moved)
        self.value.set_text(text or self.describe(value))


class Panel:
    def __init__(self):
        # The window covers the whole screen but is see-through: a click anywhere outside the card closes it.
        self.win = ui.layer_window("sasy-panel", "overlay", ("top", "bottom", "left", "right"), keyboard="on_demand")
        from gi.repository import GtkLayerShell
        GtkLayerShell.set_exclusive_zone(self.win, -1)   # cover the bar too, so clicking the bar also closes it
        self.win.connect("key-press-event", self.on_key)
        self.tiles = {}
        self.art_url = None
        self.tick = 0
        self.muted = False
        self.keyboard_device = ""

        root = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10), "glass", "panel")
        root.set_size_request(356, -1)
        root.pack_start(self.build_tiles(), False, False, 0)
        root.pack_start(self.build_sliders(), False, False, 0)
        root.pack_start(self.build_media(), False, False, 0)
        root.pack_start(self.build_power(), False, False, 0)
        root.pack_start(self.build_header(), False, False, 0)

        card = Gtk.EventBox()          # swallows clicks on the card itself
        card.add(root)
        card.connect("button-press-event", lambda *_: True)
        self.reveal = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_DOWN, transition_duration=170)
        self.reveal.add(card)
        self.reveal.set_halign(Gtk.Align.END)
        self.reveal.set_valign(Gtk.Align.START)
        self.reveal.set_margin_top(58)
        self.reveal.set_margin_end(14)
        backdrop = Gtk.EventBox()
        backdrop.set_visible_window(False)
        backdrop.add(self.reveal)
        backdrop.connect("button-press-event", lambda *_: Gtk.main_quit())
        self.win.add(backdrop)

        self.state = store.load("panel-cache")
        self.saved = json.dumps(self.state, sort_keys=True)
        try:
            self.render()
        except (AttributeError, KeyError, TypeError, ValueError):
            self.state = {}
            self.render()
        self.win.show_all()
        GLib.idle_add(lambda: self.reveal.set_reveal_child(True) and False)
        self.tiles["wifi"].main.grab_focus()   # not a footer button: a stray Enter must not lock or shut down
        self.first_paint = self.win.get_frame_clock().connect("after-paint", self.on_first_paint)

    # ---- layout

    def build_header(self):
        user = pwd.getpwuid(os.getuid())
        name = user.pw_gecos.split(",")[0].strip() or user.pw_name.capitalize()
        with open("/proc/uptime") as f:
            up = "Up " + duration(float(f.read().split()[0]) // 60)

        row = Gtk.Box(spacing=6)
        row.set_margin_start(6)
        who = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        who.set_valign(Gtk.Align.CENTER)
        who.pack_start(clip(ui.label(name, "name")), False, False, 0)
        who.pack_start(clip(ui.label(up, "hint", "small")), False, False, 0)
        row.pack_start(who, True, True, 0)
        settings = icon_button("emblem-system-symbolic", "Settings", lambda: self.leave([tool("sasy-settings")]),
                               "round")
        lock = icon_button("system-lock-screen-symbolic", "Lock the screen", lambda: self.leave(["hyprlock"]), "round")
        self.power_button = icon_button("system-shutdown-symbolic", "Power", self.on_power, "round")
        # Only controls that work are shown: no grey buttons for programs that are not installed.
        for button, usable in ((settings, tool("sasy-settings")), (lock, shutil.which("hyprlock")),
                               (self.power_button, True)):
            if usable:
                row.pack_start(button, False, False, 0)

        ask = Gtk.Box(spacing=8)
        ask.pack_start(clip(ui.label("Shut down now?", "who")), True, True, 0)
        self.cancel = Gtk.Button(label="Cancel")
        self.cancel.connect("clicked", lambda _b: self.ask_shutdown(False))
        ask.pack_start(self.cancel, False, False, 0)
        shut_down = ui.add_class(Gtk.Button(label="Shut down"), "primary")
        shut_down.connect("clicked", lambda _b: self.leave(["systemctl", "poweroff"]))
        ask.pack_start(shut_down, False, False, 0)

        self.header = Gtk.Stack()
        self.header.set_transition_type(Gtk.StackTransitionType.CROSSFADE)
        self.header.set_transition_duration(150)
        self.header.add_named(row, "who")
        self.header.add_named(ask, "ask")
        return self.header

    def build_tiles(self):
        settings = tool("sasy-settings")

        def page(name):
            return (lambda: self.leave([settings, name])) if settings else None

        spec = [
            ("wifi", "network-wireless-signal-excellent-symbolic", "Wi-Fi", self.toggle_wifi, page("wifi"),
             "Wi-Fi settings"),
            ("bluetooth", "bluetooth-active-symbolic", "Bluetooth", self.toggle_bluetooth, page("bluetooth"),
             "Bluetooth settings"),
            ("quiet", "notifications-disabled-symbolic", "Focus", self.toggle_quiet, None, ""),
            ("dark", "weather-clear-night-symbolic", "Dark mode", self.toggle_dark, None, ""),
            ("night", "night-light-symbolic", "Night light", self.toggle_night, None, ""),
            ("airplane", "airplane-mode-symbolic", "Airplane", self.toggle_airplane, None, ""),
            ("awake", "preferences-desktop-screensaver-symbolic", "Keep awake", self.toggle_awake, None, ""),
        ]
        if tool("sasy-record"):
            spec.append(("record", "media-record-symbolic", "Screen record", self.toggle_record, None, ""))
        info = {key: (icon_name, name, toggle, more, tip) for key, icon_name, name, toggle, more, tip in spec}
        top = Gtk.Grid(column_spacing=10, row_spacing=10)
        links = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2), "card")
        for key in ("wifi", "bluetooth", "airplane"):
            self.tiles[key] = Tile(*info[key])
            links.pack_start(self.tiles[key], False, False, 0)
        links.set_hexpand(True)
        top.attach(links, 0, 0, 1, 2)
        for row, key in enumerate(("quiet", "dark")):
            box = ui.add_class(Gtk.Box(), "card")
            self.tiles[key] = Tile(*info[key])
            box.pack_start(self.tiles[key], True, True, 0)
            box.set_valign(Gtk.Align.FILL)
            top.attach(box, 1, row, 1, 1)
        small = ui.add_class(Gtk.Box(homogeneous=True, spacing=4), "card")
        for key in [k for k in ("night", "awake", "record") if k in info]:
            icon_name, name, toggle, more, tip = info[key]
            self.tiles[key] = Tile(icon_name, name.replace("Screen record", "Record"), toggle, square=True)
            small.pack_start(self.tiles[key], True, True, 0)
        grid = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        grid.pack_start(top, False, False, 0)
        grid.pack_start(small, False, False, 0)
        return grid

    def build_sliders(self):
        self.volume = Slider("audio-volume-high-symbolic", "Sound", self.send_volume, lambda v: "%d%%" % v)
        self.brightness = Slider("display-brightness-symbolic", "Display", self.send_brightness,
                                 lambda v: "%d%%" % v, floor=1)
        self.keyboard = Slider("keyboard-brightness-symbolic", "Keyboard light", self.send_keyboard,
                               self.keyboard_text, top=3, step=1)
        self.keyboard.show_all()
        self.keyboard.set_no_show_all(True)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        for slider in (self.brightness, self.keyboard, self.volume):
            card = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "card")
            card.pack_start(slider, False, False, 0)
            box.pack_start(card, False, False, 0)
            if slider is self.keyboard:
                card.set_no_show_all(True)
                slider.connect("show", lambda _s, c=card: c.show())
                slider.connect("hide", lambda _s, c=card: c.hide())
        return box

    def build_power(self):
        head = Gtk.Box(spacing=8)
        head.pack_start(ui.label("Battery", "name"), False, False, 0)
        self.battery_icon = icon("battery-symbolic")
        head.pack_end(self.battery_icon, False, False, 0)
        self.battery_label = ui.label("", "hint", "small", xalign=1)
        head.pack_end(self.battery_label, False, False, 0)
        self.segments = ui.add_class(Gtk.Box(homogeneous=True, spacing=3), "segments")
        self.profile_buttons = {}
        for key, text in PROFILES:
            button = Gtk.Button(label=text)
            button.connect("clicked", lambda _b, k=key: self.pick_profile(k))
            self.profile_buttons[key] = button
            self.segments.pack_start(button, True, True, 0)
        self.profile_hint = ui.label("Install power-profiles-daemon to switch power profiles.", "hint", "small",
                                     wrap=True)
        self.profile_hint.set_no_show_all(True)
        card = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10), "card")
        for part in (head, self.segments, self.profile_hint):
            card.pack_start(part, False, False, 0)
        return card

    def build_media(self):
        self.cover_css = Gtk.CssProvider()   # the picture is this one widget's CSS background: rounded for free
        cover = ui.add_class(Gtk.Box(), "cover")
        cover.get_style_context().add_provider(self.cover_css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1)
        self.cover_stack = Gtk.Stack()
        self.cover_stack.add_named(ui.add_class(icon("audio-x-generic-symbolic", 22), "cover"), "none")
        self.cover_stack.add_named(cover, "art")
        self.cover_stack.set_valign(Gtk.Align.CENTER)

        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        text.set_valign(Gtk.Align.CENTER)
        self.track = clip(ui.label("", "name"))
        self.artist = clip(ui.label("", "hint", "small"))
        text.pack_start(self.track, False, False, 0)
        text.pack_start(self.artist, False, False, 0)

        row = Gtk.Box(spacing=6)
        row.pack_start(self.cover_stack, False, False, 0)
        row.pack_start(text, True, True, 4)
        self.play_icon = icon("media-playback-start-symbolic")
        for icon_name, tip, command in (("media-skip-backward-symbolic", "Previous track", "previous"),
                                        (None, "Play or pause", "play-pause"),
                                        ("media-skip-forward-symbolic", "Next track", "next")):
            button = ui.add_class(Gtk.Button(), "round", "flat")
            button.add(icon(icon_name) if icon_name else self.play_icon)
            button.set_tooltip_text(tip)
            button.set_valign(Gtk.Align.CENTER)
            button.connect("clicked", lambda _b, c=command: self.media_command(c))
            row.pack_start(button, False, False, 0)

        self.progress = Gtk.ProgressBar()
        card = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10), "card", "media")
        card.pack_start(row, False, False, 0)
        card.pack_start(self.progress, False, False, 0)
        card.show_all()
        card.set_no_show_all(True)
        self.media_card = card
        return card

    # ---- state: self.state is what the panel last saw; render() draws it

    def put(self, key, value):
        self.state[key] = value
        self.render(key)

    def put_tile(self, key, on, text, usable=True):
        self.put(key, {"on": on, "text": text, "usable": usable})

    def render(self, only=None):
        for key, tile in self.tiles.items():
            if only in (None, key):
                seen = self.state.get(key, {})
                tile.display(seen.get("on", False), seen.get("text", ""), seen.get("usable", True))
        if only in (None, "volume"):
            seen = self.state.get("volume", {})
            self.muted = seen.get("muted", False)
            usable = seen.get("usable", True)
            self.volume.display(seen.get("pct", 0),
                                "Muted" if self.muted else None if usable else "No sound device found", usable)
            self.volume.icon.set_from_icon_name(
                "audio-volume-muted-symbolic" if self.muted else "audio-volume-high-symbolic", Gtk.IconSize.MENU)
        if only in (None, "brightness"):
            seen = self.state.get("brightness", {})
            usable = seen.get("usable", True)
            self.brightness.display(seen.get("pct", 1), None if usable else "No screen backlight found", usable)
        if only in (None, "keyboard"):
            seen = self.state.get("keyboard", {})
            self.keyboard_device = seen.get("device", "")
            self.keyboard.set_visible(bool(self.keyboard_device))
            if self.keyboard_device:
                self.keyboard.display(seen["level"], top=seen["max"])
        if only in (None, "profile"):
            current = self.state.get("profile", "")
            for key, button in self.profile_buttons.items():
                context = button.get_style_context()
                (context.add_class if key == current else context.remove_class)("on")
            self.segments.set_sensitive(current is not None)
            self.profile_hint.set_visible(current is None)
        if only in (None, "battery"):
            seen = self.state.get("battery", {})
            self.battery_label.set_text(battery_text(seen))
            self.battery_icon.set_from_icon_name(battery_icon(seen), Gtk.IconSize.MENU)
        if only in (None, "media"):
            self.render_media(self.state.get("media"))

    def render_media(self, media):
        playing = bool(media) and media["status"] == "Playing"
        if playing and not self.tick:
            self.tick = GLib.timeout_add(1000, self.on_tick)
        elif not playing and self.tick:
            GLib.source_remove(self.tick)
            self.tick = 0
        self.media_card.set_visible(bool(media))
        if not media:
            return
        self.track.set_text(media["title"] or "Unknown track")
        self.artist.set_text(media["artist"] or "Unknown artist")
        self.play_icon.set_from_icon_name(
            "media-playback-pause-symbolic" if playing else "media-playback-start-symbolic", Gtk.IconSize.MENU)
        self.progress.set_visible(media["length"] > 0)
        self.progress.set_fraction(min(1.0, media["position"] / media["length"]) if media["length"] > 0 else 0)
        if media["art"] != self.art_url:
            self.art_url = media["art"]
            self.cover_stack.set_visible_child_name("none")
            if self.art_url:
                load_art(self.art_url, self.on_art)

    def on_art(self, url, path):
        if url == self.art_url and path:
            quoted = path.replace("\\", "\\\\").replace('"', '\\"')
            self.cover_css.load_from_data(('.cover { background-image: url("%s"); }' % quoted).encode())
            self.cover_stack.set_visible_child_name("art")
        return False

    # ---- reading the real state, after the panel is on screen and never on the UI thread

    def on_first_paint(self, clock):
        clock.disconnect(self.first_paint)
        GLib.idle_add(self.refresh)

    def refresh(self):
        for read in (self.read_wifi, self.read_bluetooth, self.read_quiet, self.read_dark, self.read_night,
                     self.read_airplane, self.read_awake, self.read_record, self.read_volume,
                     self.read_backlights, self.read_power, self.read_media):
            read()
        return False

    def read_wifi(self):
        netctl.background(wifi_state, lambda seen: self.put_tile("wifi", *seen))

    def read_bluetooth(self):
        netctl.background(bluetooth_state, lambda seen: self.put_tile("bluetooth", *seen))

    def read_quiet(self):
        def modes(out):
            if out is None:
                return self.put_tile("quiet", False, "Notifications are not running", False)
            on = "do-not-disturb" in out.split()
            self.put_tile("quiet", on, "Notifications hidden" if on else "Off")
        run(["makoctl", "mode"], modes)

    def read_dark(self):
        on = ui.theme() == "dark"
        self.put_tile("dark", on, "On" if on else "Off")

    def read_night(self):
        if not shutil.which("hyprsunset"):
            return self.put_tile("night", False, "Install hyprsunset to use", False)
        run(["pgrep", "-x", "hyprsunset"],
            lambda out: self.put_tile("night", out is not None, "Warm colours" if out is not None else "Off"))

    def read_airplane(self):
        def blocks(out):
            if out is None or not out.split() or not tool("sasy-fn"):
                return self.put_tile("airplane", False, "Not available", False)
            on = set(out.split()) == {"blocked"}
            self.put_tile("airplane", on, "Wi-Fi and Bluetooth off" if on else "Off")
        run(["rfkill", "-n", "-o", "SOFT"], blocks)

    def read_awake(self):
        on = bool(awake_pid())
        self.put_tile("awake", on, "Screen stays on" if on else "Off")

    def read_record(self):
        def status(out):
            on = (out or "").strip() == "recording"
            self.put_tile("record", on, "Recording" if on else "Off")
        if "record" in self.tiles:
            run([tool("sasy-record"), "status"], status)

    def read_volume(self):
        def volume(out):
            try:
                level = float(out.split()[1])
            except (AttributeError, IndexError, ValueError):
                return self.put("volume", {"pct": 0, "muted": False, "usable": False})
            self.put("volume", {"pct": min(100, round(level * 100)), "muted": "MUTED" in out, "usable": True})
        run(["wpctl", "get-volume", SINK], volume)

    def read_backlights(self):
        def devices(out):
            screen, keys = {"pct": 1, "usable": False}, {}
            for line in (out or "").splitlines():
                part = line.split(",")
                if len(part) != 5 or not part[2].isdigit() or not part[4].isdigit():
                    continue
                if part[1] == "backlight" and not screen["usable"]:
                    screen = {"pct": max(1, int(part[3].rstrip("%") or 1)), "usable": True}
                elif "kbd_backlight" in part[0] and not keys and int(part[4]) > 0:
                    keys = {"device": part[0], "level": int(part[2]), "max": int(part[4])}
            self.put("brightness", screen)
            self.put("keyboard", keys)
        run(["brightnessctl", "-l", "-m"], devices)

    def read_power(self):
        self.put("battery", battery())
        run(["powerprofilesctl", "get"], lambda out: self.put("profile", out.strip() if out else None))

    def read_media(self):
        def metadata(out):
            part = (out or "").rstrip("\n").split(SEP)
            if len(part) != 6 or part[0] not in ("Playing", "Paused"):
                return self.put("media", None)

            def number(text):
                return int(text) if text.isdigit() else 0
            self.put("media", {"status": part[0], "title": part[1], "artist": part[2], "art": part[3],
                               "position": number(part[4]), "length": number(part[5])})
        run(["playerctl", "metadata", "--format", MEDIA_FORMAT], metadata)

    def on_tick(self):
        self.read_media()
        return True

    def reread(self, *reads, again=()):
        """Read now, and again a little later for things that take a moment to settle (joining a network)."""
        for read in reads:
            read()
            for ms in again:
                later(ms, read)

    # ---- actions

    def toggle_wifi(self):
        on = not self.state["wifi"]["on"]
        self.tiles["wifi"].display(on, "Turning on" if on else "Turning off")
        netctl.background(lambda: netctl.wifi_set_enabled(on),
                          lambda _result: self.reread(self.read_wifi, again=(2500, 7000) if on else ()))

    def toggle_bluetooth(self):
        on = not self.state["bluetooth"]["on"]
        self.tiles["bluetooth"].display(on, "Turning on" if on else "Turning off")
        netctl.background(lambda: netctl.bt_power(on),
                          lambda _result: self.reread(self.read_bluetooth, again=(2500, 7000) if on else ()))

    def toggle_quiet(self):
        run(["makoctl", "mode", "-t", "do-not-disturb"], lambda _out: self.read_quiet())

    def toggle_dark(self):
        theme = tool("sasy-theme")
        if theme:
            return run([theme, "toggle"], lambda _out: self.read_dark(), timeout=None)
        flipped = "light\n" if ui.theme() == "dark" else "dark\n"
        os.makedirs(os.path.dirname(ui.THEME_FILE), exist_ok=True)
        with open(ui.THEME_FILE, "w") as f:
            f.write(flipped)
        self.read_dark()

    def toggle_night(self):
        if self.state["night"]["on"]:
            run(["pkill", "-x", "hyprsunset"], lambda _out: self.read_night())
        else:
            start(["hyprsunset", "-t", NIGHT_KELVIN])
            self.reread(self.read_night, again=(600,))

    def toggle_airplane(self):
        run([tool("sasy-fn"), "airplane"],
            lambda _out: self.reread(self.read_airplane, self.read_wifi, self.read_bluetooth, again=(2500, 7000)),
            timeout=None)

    def toggle_awake(self):
        pid = awake_pid()
        if pid:
            os.killpg(pid, signal.SIGTERM)
            os.remove(AWAKE_PID)
        else:
            pid = start(["systemd-inhibit", "--what=idle", "--who=Sasy", "--why=Keep awake is on",
                         "sleep", "infinity"])
            with open(AWAKE_PID, "w") as f:
                f.write(str(pid))
        self.reread(self.read_awake, again=(600,))

    def toggle_record(self):
        start([tool("sasy-record"), "toggle"])
        self.reread(self.read_record, again=(600, 2500))

    def send_volume(self, value, done):
        if self.muted:
            self.muted = False
            run(["wpctl", "set-mute", SINK, "0"], lambda _out: self.read_volume())
        run(["wpctl", "set-volume", "-l", "1", SINK, "%.2f" % (value / 100)], done)

    def send_brightness(self, value, done):
        run(["brightnessctl", "-q", "-c", "backlight", "set", "%d%%" % value], done)

    def send_keyboard(self, value, done):
        run(["brightnessctl", "-q", "-d", self.keyboard_device, "set", str(value)], done)

    def keyboard_text(self, level):
        return "Level %d of %d" % (level, self.keyboard.scale.get_adjustment().get_upper()) if level else "Off"

    def pick_profile(self, key):
        self.state["profile"] = key
        self.render("profile")
        run(["powerprofilesctl", "set", key], lambda _out: self.read_power())

    def media_command(self, command):
        run(["playerctl", command], lambda _out: self.reread(self.read_media, again=(500,)))

    def on_power(self):
        menu = tool("sasy-power")
        if menu:
            self.leave([menu])
        else:
            self.ask_shutdown(True)

    def ask_shutdown(self, asking):
        self.header.set_visible_child_name("ask" if asking else "who")
        self.win.set_focus(self.cancel if asking else self.power_button)

    def leave(self, argv):
        """Open something else (settings, lock screen, power menu) and get out of its way."""
        start(argv)
        Gtk.main_quit()

    # ---- keyboard: arrows and Tab move, Space or Enter presses, Left and Right drag a slider, Esc closes

    def on_key(self, _win, event):
        key, focus = event.keyval, self.win.get_focus()
        if key == Gdk.KEY_Escape:
            if self.header.get_visible_child_name() == "ask":
                self.ask_shutdown(False)
            else:
                Gtk.main_quit()
        elif key in (Gdk.KEY_Left, Gdk.KEY_Right) and isinstance(focus, Gtk.Scale):
            step = focus.get_adjustment().get_step_increment()
            focus.set_value(focus.get_value() + (step if key == Gdk.KEY_Right else -step))
        elif key in MOVES:
            if not self.win.child_focus(MOVES[key]):
                if key in (Gdk.KEY_Tab, Gdk.KEY_ISO_Left_Tab):
                    self.win.child_focus(MOVES[key])
                else:
                    self.win.set_focus(focus)
        elif key in (Gdk.KEY_space, Gdk.KEY_Return, Gdk.KEY_KP_Enter) and isinstance(focus, Gtk.Button):
            focus.clicked()
        else:
            return False
        return True

    def close(self):
        for slider in (self.volume, self.brightness, self.keyboard):
            slider.sender.flush()
        if json.dumps(self.state, sort_keys=True) != self.saved:
            store.save("panel-cache", self.state)


def main():
    if ui.single_instance("sasy-panel"):
        return
    ui.use_css(CSS)
    panel = Panel()
    Gtk.main()
    panel.close()
