"""Settings page: Bluetooth. Talks to BlueZ through bluetoothctl (see sasy.netctl); nothing here blocks the UI."""
from sasy import netctl, ui
from gi.repository import GLib, Gtk, Pango  # noqa: E402  (sasy.ui picks the GTK version)

TITLE = "Bluetooth"
ICON = "bluetooth-symbolic"
ORDER = 40

SCAN_SECONDS = 30


def hint_line(text):
    label = ui.label(text, "hint", wrap=True)
    label.set_margin_top(6)
    label.set_margin_bottom(6)
    label.set_margin_start(6)
    return label


class Page:
    def __init__(self):
        netctl.page_css()
        self.snap = None
        self.found = []
        self.scan = None
        self.scanned = False
        self.looking = False
        self.busy = {}          # mac -> what is happening to it ("Connecting", "Pairing"...)
        self.problems = {}      # mac -> what went wrong last time
        self.alive = True
        self.quiet = False

        self.root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18)
        card, self.status, self.switch = netctl.switch_card(ICON, TITLE)
        self.switch.connect("notify::active", self.on_switch)
        self.root.add(card)

        self.devices = ui.add_class(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "card")
        self.root.add(netctl.titled("My devices", self.devices))

        self.add = ui.add_class(Gtk.Button(label="Add device"), "flat", "net-button")
        self.add.set_tooltip_text("Look for new devices nearby")
        self.add.connect("clicked", lambda *_: self.start_scan())
        self.nearby = ui.add_class(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "card", "net-list")
        self.nearby_hint = hint_line("")
        self.nearby_hint.show()
        self.nearby.set_placeholder(self.nearby_hint)
        self.nearby.connect("row-activated", lambda _list, row: self.pair(row.device))
        self.new = netctl.titled("New devices", self.nearby, self.add)
        self.root.add(self.new)

        self.root.connect("map", lambda *_: self.refresh())
        self.root.connect("unmap", lambda *_: self.stop_scan())
        self.root.connect("destroy", self.on_destroy)

    def on_destroy(self, *_):
        self.alive = False
        self.stop_scan()

    # ---- reading the state ------------------------------------------------

    def refresh(self):
        def done(snap):
            if self.alive:
                self.snap = snap
                self.show()

        netctl.background(netctl.bt_snapshot, done)

    def show(self):
        snap = self.snap
        self.quiet = True
        self.switch.set_active(snap["powered"])
        self.switch.set_sensitive(snap["ok"])
        self.quiet = False
        connected = [d.name for d in snap["devices"] if d.connected]
        self.status.set_text(snap["error"] if not snap["ok"] else "Off" if not snap["powered"] else
                             "Connected to %s" % ", ".join(connected) if connected else "On, nothing connected")
        for child in self.devices.get_children():
            self.devices.remove(child)
        if not snap["devices"]:
            self.devices.add(hint_line(
                "No devices yet. Press Add device, then put your headphones, mouse or keyboard in pairing mode."
                if snap["powered"] else "Turn Bluetooth on to use your devices." if snap["ok"] else
                "Bluetooth cannot be used right now."))
        for i, device in enumerate(snap["devices"]):
            if i:
                self.devices.add(ui.add_class(Gtk.Box(), "row-line"))
            self.devices.add(self.device_row(device))
        self.devices.show_all()
        self.new.set_visible(snap["powered"])
        self.show_found()

    def device_row(self, device):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        box.set_margin_top(4)
        box.set_margin_bottom(4)
        line = Gtk.Box(spacing=12)
        line.add(netctl.icon(device.icon, 20))
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2, valign=Gtk.Align.CENTER)
        name = ui.label(device.name, "net-name")
        name.set_ellipsize(Pango.EllipsizeMode.END)
        text.add(name)
        state = self.busy.get(device.mac) or ("Connected" if device.connected else "Not connected")
        if device.battery is not None and device.mac not in self.busy:
            state += " · Battery %d%%" % device.battery
        text.add(ui.label(state, "hint"))
        line.pack_start(text, True, True, 0)
        forget = ui.add_class(Gtk.Button(label="Forget"), "flat", "danger", "net-button")
        forget.set_tooltip_text("Remove this device. You can pair it again later.")
        forget.connect("clicked", lambda *_: self.act(device, "Forgetting", netctl.bt_forget))
        main = ui.add_class(Gtk.Button(label="Disconnect" if device.connected else "Connect"), "net-button")
        main.connect("clicked", lambda *_: self.act(device, "Disconnecting", netctl.bt_disconnect)
                     if device.connected else self.act(device, "Connecting", netctl.bt_connect))
        for button in (forget, main):
            button.set_valign(Gtk.Align.CENTER)
            button.set_sensitive(device.mac not in self.busy)
            line.pack_end(button, False, False, 0)
        if device.mac in self.busy:
            spinner = Gtk.Spinner(valign=Gtk.Align.CENTER)
            spinner.start()
            line.pack_end(spinner, False, False, 0)
        box.add(line)
        if device.mac in self.problems:
            problem = ui.label(self.problems[device.mac], "problem", wrap=True)
            problem.set_margin_start(32)
            box.add(problem)
        return box

    def show_found(self):
        for row in self.nearby.get_children():
            self.nearby.remove(row)
        for device in self.found:
            row = Gtk.ListBoxRow()
            row.device = device
            row.set_tooltip_text("Pair and connect")
            body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            line = ui.add_class(Gtk.Box(spacing=12), "net-line")
            line.add(netctl.icon(device.icon, 20))
            line.pack_start(ui.label(device.name, "net-name"), False, False, 0)
            if device.mac in self.busy:
                line.pack_end(ui.label(self.busy[device.mac], "hint", xalign=1), False, False, 0)
                spinner = Gtk.Spinner()
                spinner.start()
                line.pack_end(spinner, False, False, 0)
            body.add(line)
            if device.mac in self.problems:
                problem = ui.label(self.problems[device.mac], "problem", wrap=True)
                problem.set_margin_start(32)
                body.add(problem)
            row.add(body)
            self.nearby.add(row)
        self.nearby_hint.set_text(
            "Looking for devices. Put your device in pairing mode." if self.scan else
            "Nothing new was found. Put your device in pairing mode, then press Scan again." if self.scanned else
            "Press Add device to look for headphones, speakers, mice and keyboards nearby.")
        self.add.set_label("Looking" if self.scan else "Scan again" if self.scanned else "Add device")
        self.add.set_sensitive(self.scan is None)
        self.nearby.show_all()

    # ---- actions --------------------------------------------------------------

    def on_switch(self, switch, _param):
        if self.quiet:
            return
        on = switch.get_active()
        self.status.set_text("Turning on" if on else "Turning off")
        if not on:
            self.stop_scan()
            self.found, self.scanned = [], False

        def done(result):
            if self.alive and not result[0]:
                self.status.set_text(result[1])
                GLib.timeout_add_seconds(4, lambda: self.refresh() and False)
            elif self.alive:
                self.refresh()

        netctl.background(lambda: netctl.bt_power(on), done)

    def act(self, device, doing, action):
        """Connect, disconnect or forget a paired device."""
        self.busy[device.mac] = doing
        self.problems.pop(device.mac, None)
        self.show()

        def done(result):
            ok, message = result
            self.busy.pop(device.mac, None)
            if not ok:
                self.problems[device.mac] = message
            if self.alive:
                self.refresh()

        netctl.background(lambda: action(device.mac), done)

    def pair(self, device):
        if self.busy:
            return
        self.busy[device.mac] = "Pairing"
        self.problems.pop(device.mac, None)
        self.show_found()

        def done(result):
            ok, message = result
            self.busy.pop(device.mac, None)
            if message:
                self.problems[device.mac] = message
            if ok:
                self.found = [d for d in self.found if d.mac != device.mac]
            if self.alive:
                self.refresh()

        netctl.background(lambda: netctl.bt_pair(device.mac), done)

    def start_scan(self):
        if self.scan:
            return
        self.scan = netctl.bt_scan(SCAN_SECONDS)
        if self.scan is None:
            self.status.set_text("Bluetooth tools are not installed on this laptop.")
            return
        self.problems = {mac: text for mac, text in self.problems.items()
                         if any(d.mac == mac for d in self.snap["devices"])}
        self.show_found()
        GLib.timeout_add(1500, self.look)

    def look(self):
        """Runs every 1.5 s while a scan is on: list what has been found so far."""
        if not self.alive or self.scan is None:
            return False
        ended = self.scan.poll() is not None
        if ended:
            self.scan, self.scanned = None, True
        if self.looking and not ended:
            return True
        self.looking = True
        known = self.found

        def done(found):
            self.looking = False
            if self.alive and not self.busy:
                self.found = found
                self.show_found()

        netctl.background(lambda: netctl.bt_found(known), done)
        return not ended

    def stop_scan(self):
        if self.scan:
            self.scan.terminate()
            self.scan, self.scanned = None, True


def build(window):
    return Page().root
