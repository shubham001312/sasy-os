"""Settings page: Sound. Talks to PipeWire through wpctl (see sasy.netctl); nothing here blocks the UI."""
import time

from sasy import netctl, ui
from gi.repository import GLib, Gtk, Pango  # noqa: E402  (sasy.ui picks the GTK version)

TITLE = "Sound"
ICON = "audio-volume-high-symbolic"
ORDER = 50

POLL_SECONDS = 3
SPEAKER = ("audio-volume-high-symbolic", "audio-volume-muted-symbolic")
MICROPHONE = ("microphone-sensitivity-high-symbolic", "microphone-sensitivity-muted-symbolic")


class Volume:
    """Mute button, slider and percent for one device or app."""

    def __init__(self, node, icons, name=None):
        self.node_id = node.id
        self.icons = icons
        self.quiet = True
        self.touched = 0
        self.box = Gtk.Box(spacing=10)
        if name:
            label = ui.label(name, "net-name")
            label.set_ellipsize(Pango.EllipsizeMode.END)
            label.set_size_request(170, -1)
            label.set_max_width_chars(20)
            self.box.add(label)
        self.mute = ui.add_class(Gtk.ToggleButton(), "flat", "net-button")
        self.mute.connect("toggled", self.on_mute)
        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1)
        self.scale.set_draw_value(False)
        self.scale.set_increments(5, 10)
        self.scale.connect("value-changed", self.on_move)
        self.percent = ui.label("", "hint", xalign=1)
        self.percent.set_width_chars(5)
        self.box.add(self.mute)
        self.box.pack_start(self.scale, True, True, 0)
        self.box.add(self.percent)
        self.show(node, force=True)

    def show(self, node, force=False):
        """Take over the real volume, unless the user moved this slider a moment ago."""
        if not force and time.monotonic() - self.touched < 2:
            return
        self.quiet = True
        self.scale.set_value(round(min(node.volume, 1.0) * 100))
        self.mute.set_active(node.muted)
        self.quiet = False
        self.paint()

    def paint(self):
        muted = self.mute.get_active()
        self.mute.set_image(netctl.icon(self.icons[muted], 16))
        self.mute.set_tooltip_text("Turn the sound back on" if muted else "Mute")
        self.percent.set_text("Muted" if muted else "%d%%" % self.scale.get_value())

    def on_move(self, scale):
        if self.quiet:
            return
        self.touched = time.monotonic()
        self.paint()
        node_id, value = self.node_id, scale.get_value()
        netctl.latest("volume-%d" % node_id, lambda: netctl.sound_set_volume(node_id, value))

    def on_mute(self, button):
        if self.quiet:
            return
        self.touched = time.monotonic()
        self.paint()
        node_id, muted = self.node_id, button.get_active()
        netctl.latest("mute-%d" % node_id, lambda: netctl.sound_set_mute(node_id, muted))


class Page:
    def __init__(self):
        netctl.page_css()
        self.shape = None       # which devices and apps the widgets were built for
        self.volumes = {}
        self.timer = 0
        self.alive = True

        self.root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18)
        self.test = ui.add_class(Gtk.Button(label="Test sound"), "flat", "net-button")
        self.test.set_tooltip_text("Play a short chime: left speaker, then right")
        self.test.connect("clicked", self.on_test)
        self.problem = ui.label("", "problem", wrap=True)
        self.problem.set_no_show_all(True)
        self.cards = {}
        for key, title, button in (("sinks", "Output", self.test), ("sources", "Input", None),
                                   ("streams", "Apps playing now", None)):
            self.cards[key] = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "card")
            self.cards[key].group = netctl.titled(title, self.cards[key], button)
            self.root.add(self.cards[key].group)
            if key == "sinks":
                self.root.add(self.problem)
        for part in self.cards["streams"].group.get_children():
            part.show_all()
        self.cards["streams"].group.set_no_show_all(True)       # stays hidden until an app plays something
        self.cards["sinks"].add(ui.label("Checking", "hint"))

        self.root.connect("map", self.on_map)
        self.root.connect("unmap", self.on_unmap)
        self.root.connect("destroy", self.on_destroy)

    def on_map(self, *_):
        self.refresh()
        if not self.timer:
            self.timer = GLib.timeout_add_seconds(POLL_SECONDS, lambda: self.refresh() or True)

    def on_unmap(self, *_):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0

    def on_destroy(self, *_):
        self.alive = False
        self.on_unmap()

    def refresh(self):
        netctl.background(netctl.sound_snapshot, lambda snap: self.alive and self.show(snap))

    def show(self, snap):
        if not snap["ok"]:
            snap = dict(snap, sinks=[], sources=[], streams=[])
        shape = [snap["ok"]] + [[(n.id, n.name, n.default) for n in snap[key]] for key in self.cards]
        if shape != self.shape:
            self.shape = shape
            self.build(snap)
            return
        for key in self.cards:
            for node in snap[key]:
                if node.id in self.volumes:
                    self.volumes[node.id].show(node)

    def build(self, snap):
        self.volumes = {}
        self.test.set_visible(bool(snap["sinks"]))
        empty = dict(sinks=snap.get("error") or "No speakers or headphones were found. Plug some in.",
                     sources="Sound cannot be recorded right now." if not snap["ok"] else
                             "No microphone was found. Plug one in.")
        for key, icons in (("sinks", SPEAKER), ("sources", MICROPHONE)):
            card = self.cards[key]
            for child in card.get_children():
                card.remove(child)
            nodes = snap[key]
            if not nodes:
                card.add(ui.label(empty[key], "hint", wrap=True))
            chosen = next((n for n in nodes if n.default), nodes[0] if nodes else None)
            for node in nodes:
                card.add(self.pick_row(node, node is chosen, key))
            if chosen:
                card.add(ui.add_class(Gtk.Box(), "row-line"))
                self.volumes[chosen.id] = Volume(chosen, icons)
                self.volumes[chosen.id].box.set_margin_top(6)
                card.add(self.volumes[chosen.id].box)
            card.show_all()
        apps = self.cards["streams"]
        for child in apps.get_children():
            apps.remove(child)
        for node in snap["streams"]:
            self.volumes[node.id] = Volume(node, SPEAKER, name=node.name)
            apps.add(self.volumes[node.id].box)
        apps.show_all()
        apps.group.set_visible(bool(snap["streams"]))

    def pick_row(self, node, chosen, key):
        """One device to choose from; the one in use has a tick."""
        button = ui.add_class(Gtk.Button(), "flat", "net-pick")
        line = Gtk.Box(spacing=12)
        line.add(netctl.icon("audio-speakers-symbolic" if key == "sinks" else "audio-input-microphone-symbolic"))
        name = ui.label(node.name, "net-name")
        name.set_ellipsize(Pango.EllipsizeMode.END)
        line.pack_start(name, True, True, 0)
        if chosen:
            line.pack_end(netctl.icon("object-select-symbolic", 16), False, False, 0)
            line.pack_end(ui.label("In use", "hint", xalign=1), False, False, 0)
            button.set_tooltip_text("Sound %s here" % ("plays" if key == "sinks" else "is recorded"))
        else:
            button.set_tooltip_text("Use this one")
            button.connect("clicked", lambda *_: self.choose(node.id))
        button.add(line)
        return button

    def choose(self, node_id):
        netctl.background(lambda: netctl.sound_set_default(node_id), lambda _ok: self.alive and self.refresh())

    def on_test(self, button):
        button.set_sensitive(False)
        button.set_label("Playing")
        self.problem.hide()

        def done(result):
            ok, message = result
            if not self.alive:
                return
            button.set_sensitive(True)
            button.set_label("Test sound")
            if not ok:
                self.problem.set_text(message)
                self.problem.show()

        netctl.background(netctl.sound_test, done)


def build(window):
    return Page().root
