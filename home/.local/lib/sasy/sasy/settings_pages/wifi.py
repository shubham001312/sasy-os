"""Settings page: Wi-Fi. Talks to NetworkManager through nmcli (see sasy.netctl); nothing here blocks the UI."""
from types import SimpleNamespace

from sasy import netctl, ui
from gi.repository import Gdk, Gtk, Pango  # noqa: E402  (sasy.ui picks the GTK version)

TITLE = "Wi-Fi"
ICON = "network-wireless-symbolic"
ORDER = 30

HIDDEN = "\0hidden"     # row key of "Hidden network"; no real network name can contain \0
CANNOT_JOIN = {
    "work": "This is a work or school network that asks for a user name. Sasy cannot set these up yet.",
    "old": "This network uses very old security (WEP) that is not safe, so Sasy does not join it.",
}


def password_box(on_enter):
    """A password entry with a show/hide button beside it. -> (box, entry)"""
    entry = Gtk.Entry(visibility=False, placeholder_text="Password", input_purpose=Gtk.InputPurpose.PASSWORD)
    entry.set_width_chars(26)
    entry.connect("activate", on_enter)
    eye = ui.add_class(Gtk.ToggleButton(image=netctl.icon("view-reveal-symbolic", 16)), "flat", "net-button")
    eye.set_tooltip_text("Show or hide the password")
    eye.connect("toggled", lambda button: entry.set_visibility(button.get_active()))
    box = Gtk.Box(spacing=6)
    box.add(entry)
    box.add(eye)
    return box, entry


class Page:
    def __init__(self):
        netctl.page_css()
        self.snap = None
        self.rows = {}
        self.open = None        # key of the row whose password form or error is showing
        self.busy = None        # key of the row that is connecting
        self.asked = 0
        self.alive = True
        self.quiet = False

        self.root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18)
        card, self.status, self.switch = netctl.switch_card(ICON, TITLE)
        self.switch.connect("notify::active", self.on_switch)
        self.root.add(card)

        self.rescan = ui.add_class(Gtk.Button(label="Refresh"), "flat", "net-button")
        self.rescan.set_tooltip_text("Look for networks again")
        self.rescan.connect("clicked", lambda *_: self.refresh("yes"))
        self.list = ui.add_class(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "card", "net-list")
        self.empty = ui.label("Looking for networks", "hint", wrap=True)
        self.empty.set_margin_top(10)
        self.empty.set_margin_bottom(10)
        self.empty.set_margin_start(10)
        self.empty.show()
        self.list.set_placeholder(self.empty)
        self.list.connect("row-activated", lambda _list, row: self.on_row(row.key))
        self.root.add(netctl.titled("Networks", self.list, self.rescan))

        self.root.connect("map", lambda *_: self.refresh("no", then="auto"))
        self.root.connect("destroy", self.on_destroy)

    def on_destroy(self, *_):
        self.alive = False

    # ---- reading the state ------------------------------------------------

    def refresh(self, rescan="no", then=None):
        self.asked += 1
        ticket = self.asked
        if rescan == "yes":
            self.rescan.set_sensitive(False)
            self.rescan.set_label("Looking")

        def done(snap):
            if not self.alive:
                return
            if rescan == "yes":
                self.rescan.set_sensitive(True)
                self.rescan.set_label("Refresh")
            if ticket == self.asked or then:
                self.show(snap)
            if then and ticket == self.asked:
                self.refresh(then)

        netctl.background(lambda: netctl.wifi_snapshot(rescan), done)

    def show(self, snap):
        self.snap = snap
        on = snap["ok"] and snap["enabled"] and bool(snap["device"])
        self.quiet = True
        self.switch.set_active(on)
        self.switch.set_sensitive(snap["ok"] and bool(snap["device"]))
        self.quiet = False
        self.rescan.set_visible(on)
        current = next((n for n in snap.get("networks", []) if n.in_use), None)
        if not snap["ok"]:
            text = snap["error"]
        elif not snap["device"]:
            text = "No Wi-Fi adapter was found on this laptop."
        elif not snap["enabled"]:
            text = "Off"
        elif current:
            parts = ["Connected to %s" % current.ssid, "%s signal" % netctl.signal_level(current.signal)[1]]
            text = " · ".join(parts + ([snap["ip"]] if snap["ip"] else []))
        else:
            text = "Not connected. Pick a network below."
        self.status.set_text(text)
        if self.open is None and self.busy is None:
            self.fill()

    def fill(self):
        snap = self.snap
        for row in self.list.get_children():
            self.list.remove(row)
        self.rows = {}
        on = snap["ok"] and snap["enabled"] and bool(snap["device"])
        if on:
            saved = {s.ssid: s.uuid for s in snap["saved"]}
            for net in snap["networks"]:
                self.list.add(self.network_row(net, saved.get(net.ssid)))
            self.list.add(self.hidden_row())
        self.empty.set_text("Looking for networks" if on else
                            "Turn Wi-Fi on to see the networks around you." if snap["ok"] and snap["device"] else
                            "Wi-Fi cannot be used right now.")
        self.list.show_all()

    # ---- rows ---------------------------------------------------------------

    def new_row(self, key, icon_name, name):
        """The part every row shares: icon, name, state text, spinner, and a fold-out area underneath."""
        r = SimpleNamespace(key=key, ssid=name, security="", uuid=None, hidden=key == HIDDEN, rest="")
        r.row = Gtk.ListBoxRow()
        r.row.key = key
        r.line = ui.add_class(Gtk.Box(spacing=12), "net-line")
        r.line.add(netctl.icon(icon_name))
        title = ui.label(name, "net-name")
        title.set_ellipsize(Pango.EllipsizeMode.END)
        r.line.pack_start(title, False, False, 0)
        r.state = ui.label("", "hint", xalign=1)
        r.spinner = Gtk.Spinner(no_show_all=True)
        r.form = Gtk.Box(spacing=8, no_show_all=True)
        r.problem = ui.label("", "problem", wrap=True)
        r.problem.set_no_show_all(True)
        fold = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        fold.set_margin_top(10)
        fold.set_margin_start(30)
        fold.add(r.form)
        fold.add(r.problem)
        fold.connect("key-press-event", self.on_fold_key, key)
        r.fold = Gtk.Revealer(transition_duration=150)
        r.fold.add(fold)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        body.add(r.line)
        body.add(r.fold)
        r.row.add(body)
        self.rows[key] = r
        return r

    def network_row(self, net, uuid):
        r = self.new_row(net.ssid, netctl.signal_level(net.signal)[0], net.ssid)
        r.security, r.uuid, r.in_use = net.security, uuid, net.in_use
        kind = netctl.security_kind(net.security)
        if kind != "open":
            lock = netctl.icon("changes-prevent-symbolic", 14)
            lock.set_tooltip_text("Needs a password")
            r.line.pack_start(lock, False, False, 0)
        r.row.set_tooltip_text("%s signal" % netctl.signal_level(net.signal)[1])
        if uuid:
            forget = ui.add_class(Gtk.Button(label="Forget"), "flat", "danger", "net-button")
            forget.set_tooltip_text("Remove this network and its saved password")
            forget.connect("clicked", lambda *_: self.forget(net.ssid))
            r.line.pack_end(forget, False, False, 0)
        r.rest = "Connected" if net.in_use else "Saved" if uuid else ""
        r.state.set_text(r.rest)
        r.line.pack_end(r.state, False, False, 0)
        r.line.pack_end(r.spinner, False, False, 0)
        box, r.entry = password_box(lambda *_: self.connect(net.ssid, r.entry.get_text()))
        go = ui.add_class(Gtk.Button(label="Connect"), "primary")
        go.connect("clicked", lambda *_: self.connect(net.ssid, r.entry.get_text()))
        self.fill_form(r, box, go)
        return r.row

    def hidden_row(self):
        r = self.new_row(HIDDEN, "list-add-symbolic", "Hidden network")
        r.in_use = False
        r.line.pack_end(r.state, False, False, 0)
        r.line.pack_end(r.spinner, False, False, 0)
        r.name = Gtk.Entry(placeholder_text="Network name")
        r.name.set_width_chars(20)
        box, r.entry = password_box(lambda *_: self.connect_hidden())
        r.entry.set_placeholder_text("Password (empty if none)")
        r.name.connect("activate", lambda *_: r.entry.grab_focus())
        go = ui.add_class(Gtk.Button(label="Connect"), "primary")
        go.connect("clicked", lambda *_: self.connect_hidden())
        self.fill_form(r, r.name, box, go)
        return r.row

    @staticmethod
    def fill_form(r, *widgets):
        for widget in widgets:
            widget.show_all()       # the form itself stays hidden until its row is opened
            r.form.add(widget)

    # ---- actions --------------------------------------------------------------

    def on_switch(self, switch, _param):
        if self.quiet:
            return
        on = switch.get_active()
        self.status.set_text("Turning on" if on else "Turning off")
        self.close()
        netctl.background(lambda: netctl.wifi_set_enabled(on), lambda _result: self.refresh("auto" if on else "no"))

    def on_row(self, key):
        r = self.rows[key]
        if self.busy or r.in_use:
            return
        if self.open == key and r.form.get_visible():
            self.close()
            self.fill()
            if key in self.rows:
                self.rows[key].row.grab_focus()
            return
        self.close()
        kind = "password" if r.hidden else netctl.security_kind(r.security)
        if kind in CANNOT_JOIN:
            self.fail(key, CANNOT_JOIN[kind])
        elif r.uuid or kind == "open":
            self.connect(key)
        else:
            self.unfold(key, form=True)
            (r.name if r.hidden else r.entry).grab_focus()

    def on_fold_key(self, _widget, event, key):
        if event.keyval != Gdk.KEY_Escape or self.busy:
            return False
        self.close()
        self.rows[key].row.grab_focus()
        return True

    def unfold(self, key, form):
        r = self.rows[key]
        self.open = key
        r.form.set_visible(form)
        r.fold.set_reveal_child(True)

    def close(self):
        r = self.rows.get(self.open)
        if r:
            r.fold.set_reveal_child(False)
            r.problem.hide()
        self.open = None

    def fail(self, key, message, form=False):
        r = self.rows[key]
        r.problem.set_text(message)
        r.problem.show()
        self.unfold(key, form or r.form.get_visible())

    def working(self, key, text):
        r = self.rows[key]
        self.busy = key
        r.problem.hide()
        r.form.set_sensitive(False)
        r.state.set_text(text)
        r.spinner.show()
        r.spinner.start()

    def rested(self, key):
        r = self.rows[key]
        self.busy = None
        r.spinner.stop()
        r.spinner.hide()
        r.state.set_text(r.rest)
        r.form.set_sensitive(True)

    def connect(self, key, password=None, ssid=None):
        r = self.rows[key]
        if self.busy:
            return
        if password is not None and netctl.password_problem(password):
            self.fail(key, netctl.password_problem(password), form=True)
            return
        self.working(key, "Connecting")

        def done(result):
            ok, message = result
            if not self.alive:
                return
            self.rested(key)
            if ok:
                self.close()
                self.refresh("no")
                return
            wrong = message.startswith("Wrong password")
            self.fail(key, message, form=wrong)
            if r.form.get_visible():
                r.entry.grab_focus()

        name, security, uuid, hidden = ssid or r.ssid, r.security, r.uuid, r.hidden
        netctl.background(lambda: netctl.wifi_connect(name, security, password, uuid, hidden), done)

    def connect_hidden(self):
        r = self.rows[HIDDEN]
        name = r.name.get_text().strip()
        if not name:
            self.fail(HIDDEN, "Type the name of the network first.", form=True)
            r.name.grab_focus()
            return
        self.connect(HIDDEN, r.entry.get_text() or None, ssid=name)

    def forget(self, key):
        r = self.rows[key]
        if self.busy:
            return
        self.close()
        self.working(key, "Forgetting")

        def done(result):
            ok, message = result
            if not self.alive:
                return
            self.rested(key)
            if ok:
                self.refresh("no")
            else:
                self.fail(key, message)

        uuid = r.uuid
        netctl.background(lambda: netctl.wifi_forget(uuid), done)


def build(window):
    return Page().root
