"""Wi-Fi (nmcli), Bluetooth (bluetoothctl) and sound (wpctl): run the tools and read what they print.

Nothing here imports GTK at module level, so a panel, a script or a test can use it without a display.
Every call that starts a program blocks: call it through background(), never on the UI thread.
"""
import math
import os
import re
import shutil
import struct
import subprocess
import threading
import wave
from collections import namedtuple

Result = namedtuple("Result", "code out err")
MISSING, TIMED_OUT = 127, 124


def run(args, stdin=None, timeout=10):
    """Run a tool with English messages. code is MISSING if it is not installed, TIMED_OUT if it hung."""
    env = dict(os.environ, LC_ALL="C")
    try:
        done = subprocess.run(args, input=stdin, capture_output=True, text=True, errors="replace",
                              timeout=timeout, env=env)
        return Result(done.returncode, done.stdout, done.stderr)
    except FileNotFoundError:
        return Result(MISSING, "", "")
    except subprocess.TimeoutExpired:
        return Result(TIMED_OUT, "", "")
    except OSError as e:
        return Result(1, "", str(e))


def background(work, done):
    """Run work() in a thread, then done(result) on the GTK main loop."""
    from gi.repository import GLib

    def job():
        result = work()
        GLib.idle_add(lambda: done(result) and False)

    threading.Thread(target=job, daemon=True).start()


_latest = {}
_latest_lock = threading.Lock()


def latest(name, job):
    """Run job() in a thread. While one job with this name runs, only the newest waiting one is kept, so
    dragging a slider never queues up a hundred commands."""
    def drain():
        while True:
            with _latest_lock:
                todo = _latest[name]
                if todo is None:
                    del _latest[name]
                    return
                _latest[name] = None
            try:
                todo()
            except Exception as error:   # a failed command must not stop this slider for good
                print("sasy: %s failed: %r" % (name, error), flush=True)

    with _latest_lock:
        running = name in _latest
        _latest[name] = job
    if not running:
        threading.Thread(target=drain, daemon=True).start()


# ---- Wi-Fi (NetworkManager) ---------------------------------------------------------------------

Network = namedtuple("Network", "ssid signal security in_use")
Saved = namedtuple("Saved", "uuid name ssid")
UUID = re.compile(r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}")
PSK_LINE = "802-11-wireless-security.psk:%s\n"


def split_terse(line):
    """One line of `nmcli -t` -> its fields. nmcli writes ':' inside a value as '\\:' and '\\' as '\\\\'."""
    fields, current, i = [], [], 0
    while i < len(line):
        c = line[i]
        if c == "\\" and i + 1 < len(line):
            current.append(line[i + 1])
            i += 2
            continue
        if c == ":":
            fields.append("".join(current))
            current = []
        else:
            current.append(c)
        i += 1
    fields.append("".join(current))
    return fields


def parse_wifi_list(text):
    """`nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list` -> networks, the connected one first, then
    strongest first. One entry per name (a router often shows up as several access points); hidden ones dropped."""
    best = {}
    for line in text.splitlines():
        fields = split_terse(line)
        if len(fields) != 4 or not fields[3].strip() or not fields[1].isdigit():
            continue
        net = Network(fields[3], int(fields[1]), fields[2].strip().replace("--", ""), fields[0].strip() == "*")
        old = best.get(net.ssid)
        if old is None or (net.in_use, net.signal) > (old.in_use, old.signal):
            best[net.ssid] = net
    return sorted(best.values(), key=lambda n: (not n.in_use, -n.signal, n.ssid.lower()))


def parse_saved(text):
    """`nmcli -t -f connection.uuid,connection.id,802-11-wireless.ssid connection show <uuid>...` -> [Saved].
    This form prints one 'key:value' per line and does not escape the value. Profiles without a Wi-Fi name
    (wired, VPN) are dropped."""
    saved, entry = [], {}
    for line in text.splitlines() + ["connection.uuid:"]:
        key, _, value = line.partition(":")
        if key == "connection.uuid":
            if entry.get("802-11-wireless.ssid"):
                saved.append(Saved(entry["connection.uuid"], entry.get("connection.id", ""),
                                   entry["802-11-wireless.ssid"]))
            entry = {}
        if key:
            entry[key] = value
    return saved


def parse_wifi_uuids(text):
    """`nmcli -t -f UUID,TYPE connection show` -> uuids of the Wi-Fi profiles."""
    rows = (split_terse(line) for line in text.splitlines())
    return [r[0] for r in rows if len(r) == 2 and r[1] == "802-11-wireless"]


def parse_wifi_device(text):
    """`nmcli -t -f DEVICE,TYPE,STATE device status` -> (device, state) of the Wi-Fi adapter, or ('', '')."""
    for line in text.splitlines():
        fields = split_terse(line)
        if len(fields) == 3 and fields[1] == "wifi":
            return fields[0], fields[2]
    return "", ""


def parse_ip(text):
    """`nmcli -t -f IP4.ADDRESS device show <dev>` -> '192.168.1.23' or ''."""
    for line in text.splitlines():
        key, _, value = line.partition(":")
        if key.startswith("IP4.ADDRESS"):
            return value.split("/")[0]
    return ""


def security_kind(security):
    """nmcli's SECURITY column -> open | password | work | old."""
    words = security.upper().split()
    if not words or words == ["OWE"]:
        return "open"
    if "802.1X" in words:
        return "work"
    if words == ["WEP"]:
        return "old"
    return "password"


def key_mgmt(security):
    words = security.upper().split()
    if words == ["OWE"]:
        return "owe"
    if words == ["WPA3"]:
        return "sae"
    return "wpa-psk" if words else ""


def signal_level(signal):
    """0-100 -> (icon name, word)."""
    for floor, name, word in ((75, "excellent", "Excellent"), (50, "good", "Good"), (25, "ok", "Fair"),
                              (0, "weak", "Weak")):
        if signal >= floor:
            return "network-wireless-signal-%s-symbolic" % name, word


def password_problem(password):
    """Why a Wi-Fi password cannot be right, or '' if it could be."""
    if len(password) < 8:
        return "Wi-Fi passwords have at least 8 characters."
    if len(password) > 63 and not re.fullmatch(r"[0-9a-fA-F]{64}", password):
        return "Wi-Fi passwords have at most 63 characters."
    if "\n" in password or "\r" in password:
        return "A password cannot contain a line break."
    if password != password.strip() or "\\" in password:
        # nmcli's password file trims spaces at the ends and reads \ as an escape: say so instead of
        # reporting a wrong password later
        return "Passwords with a space at the start or end, or a \\, are not supported here yet."
    return ""


def wifi_error(result, secured=False):
    """What went wrong, in plain words, from a failed nmcli run."""
    text = result.err + result.out
    if result.code == MISSING:
        return "NetworkManager is not installed, so Wi-Fi cannot be set up here."
    if "is not running" in text or "Could not create NMClient" in text:
        return "The network service is not running. Restart the laptop and try again."
    if "Secrets were required" in text or "not given in 'passwd-file'" in text or "supplicant" in text.lower():
        return "Wrong password. Check it and try again." if secured else "This network asked for a password."
    if "could not be found" in text or "No network with SSID" in text:
        return "Network out of range. Move closer to the router and try again."
    if "IP configuration could not be reserved" in text:
        return "The router did not give this laptop an address. Restart the router, then try again."
    if "No suitable device found" in text or "No Wi-Fi device found" in text:
        return "Wi-Fi is off or the laptop has no Wi-Fi adapter. Turn Wi-Fi on and try again."
    if result.code == TIMED_OUT or "Timeout expired" in text:
        if secured:
            return "It took too long to connect. Check the password and move closer to the router."
        return "It took too long to connect. Move closer to the router and try again."
    if "ot authorized" in text or "nsufficient privileges" in text:
        return "This account is not allowed to change network settings."
    lines = [line for line in text.strip().splitlines() if line.strip()]
    detail = re.sub(r"^(Error|Warning): ", "", lines[-1]) if lines else "no reason given"
    return "Could not connect: %s" % detail.rstrip(".") + "."


def nmcli(*args, stdin=None, timeout=10):
    return run(["nmcli"] + list(args), stdin=stdin, timeout=timeout)


def wifi_snapshot(rescan="no"):
    """Everything the Wi-Fi page shows. rescan: no (instant) | auto | yes (waits for a fresh scan)."""
    radio = nmcli("-t", "-f", "WIFI", "radio")
    if radio.code:
        return dict(ok=False, error=wifi_error(radio))
    device, state = parse_wifi_device(nmcli("-t", "-f", "DEVICE,TYPE,STATE", "device", "status").out)
    snap = dict(ok=True, enabled=radio.out.strip() == "enabled", device=device, state=state, ip="",
                networks=[], saved=[])
    if not device:
        return snap
    listing = nmcli("-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list", "--rescan", rescan,
                    timeout=25)
    if listing.code and rescan != "no":
        listing = nmcli("-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list", "--rescan", "no")
    snap["networks"] = parse_wifi_list(listing.out) if snap["enabled"] else []
    uuids = parse_wifi_uuids(nmcli("-t", "-f", "UUID,TYPE", "connection", "show").out)
    if uuids:
        snap["saved"] = parse_saved(nmcli("-t", "-f", "connection.uuid,connection.id,802-11-wireless.ssid",
                                          "connection", "show", *uuids).out)
    if state.startswith("connected"):
        snap["ip"] = parse_ip(nmcli("-t", "-f", "IP4.ADDRESS", "device", "show", device).out)
    return snap


def wifi_set_enabled(on):
    return nmcli("radio", "wifi", "on" if on else "off")


def wifi_connect(ssid, security="", password=None, uuid=None, hidden=False):
    """Join a network. uuid = a saved profile to use; otherwise a new profile is made (and removed again if
    joining fails). The password goes to nmcli on its standard input, never on a command line. -> (ok, message)"""
    created = uuid is None
    if created:
        add = ["connection", "add", "type", "wifi", "con-name", ssid, "ssid", ssid]
        if hidden:
            add += ["wifi.hidden", "yes"]
        if password is not None:
            add += ["wifi-sec.key-mgmt", key_mgmt(security) or "wpa-psk"]
        elif key_mgmt(security) == "owe":
            add += ["wifi-sec.key-mgmt", "owe"]
        made = nmcli(*add)
        found = UUID.search(made.out)
        if made.code or not found:
            return False, wifi_error(made)
        uuid = found.group(0)
    up = ["--wait", "30", "connection", "up", "uuid", uuid]
    secret = None
    if password is not None:
        up += ["passwd-file", "/dev/stdin"]
        secret = PSK_LINE % password
    result = nmcli(*up, stdin=secret, timeout=45)
    if result.code == 0:
        return True, ""
    if created:
        nmcli("connection", "delete", "uuid", uuid)
    return False, wifi_error(result, secured=password is not None or security_kind(security) != "open")


def wifi_forget(uuid):
    result = nmcli("connection", "delete", "uuid", uuid)
    return result.code == 0, "" if result.code == 0 else wifi_error(result)


# ---- Bluetooth (BlueZ) --------------------------------------------------------------------------

BtDevice = namedtuple("BtDevice", "mac name icon connected battery")
_ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|[\x01\x02\r]")
_MAC = r"(?:[0-9A-F]{2}:){5}[0-9A-F]{2}"
BT_ICONS = {
    "audio-headset": "audio-headset-symbolic", "audio-headphones": "audio-headphones-symbolic",
    "audio-card": "audio-speakers-symbolic", "input-keyboard": "input-keyboard-symbolic",
    "input-mouse": "input-mouse-symbolic", "input-gaming": "input-gaming-symbolic",
    "input-tablet": "input-tablet-symbolic", "phone": "phone-symbolic", "computer": "computer-symbolic",
}


def clean(text):
    """bluetoothctl colours its output even into a pipe; strip that."""
    return _ANSI.sub("", text)


def parse_bt_show(text):
    """`bluetoothctl show` -> True/False for powered, or None when there is no Bluetooth adapter."""
    found = re.search(r"^\s*Powered: (yes|no)", clean(text), re.M)
    return None if not found else found.group(1) == "yes"


def parse_bt_devices(text):
    """`bluetoothctl devices [Paired]` -> [(mac, name)]. Devices that only announce an address are dropped."""
    devices = []
    for mac, name in re.findall(r"^Device (%s) (.*)$" % _MAC, clean(text), re.M):
        name = name.strip()
        if name and name.replace("-", ":").upper() != mac:
            devices.append((mac, name))
    return devices


def parse_bt_info(text):
    """`bluetoothctl info <mac>` -> dict(name, icon, paired, connected, battery). battery is None if unknown."""
    info = {}
    for line in clean(text).splitlines():
        key, sep, value = line.strip().partition(": ")
        if sep:
            info.setdefault(key, value.strip())
    battery = re.search(r"\((\d+)\)", info.get("Battery Percentage", ""))
    return dict(name=info.get("Alias") or info.get("Name", ""),
                icon=BT_ICONS.get(info.get("Icon", ""), "bluetooth-symbolic"),
                paired=info.get("Paired") == "yes", connected=info.get("Connected") == "yes",
                battery=int(battery.group(1)) if battery else None)


def bt_error(result, doing="connect"):
    text = clean(result.out + result.err)
    if result.code == MISSING:
        return "Bluetooth tools are not installed on this laptop."
    if result.code == TIMED_OUT and doing not in ("pair", "status"):
        return "The Bluetooth service did not answer. Restart the laptop and try again."
    if "No default controller" in text:
        return "No Bluetooth adapter was found."
    if doing == "status":
        return "Bluetooth is not available: its service is not running or the laptop has no adapter."
    if "not available" in text:
        return "That device is no longer in range. Put it in pairing mode and scan again."
    if "Blocked" in text or "rfkill" in text.lower():
        return "Bluetooth is blocked by flight mode. Turn flight mode off and try again."
    if "AuthenticationFailed" in text or "AuthenticationRejected" in text or "AuthenticationCanceled" in text:
        return "The device refused to pair. Put it in pairing mode and try again."
    if "AlreadyExists" in text:
        return "This device is already paired."
    if doing == "pair":
        return "Could not pair. Keep the device close and in pairing mode, then try again."
    if doing == "power":
        return "Could not switch Bluetooth. Restart the laptop and try again."
    return "Could not connect. Make sure the device is switched on and close by."


def bluetoothctl(*args, timeout=6):
    return run(["bluetoothctl"] + list(args), timeout=timeout)


def bt_device(mac, name=""):
    info = parse_bt_info(bluetoothctl("info", mac).out)
    return BtDevice(mac, info["name"] or name, info["icon"], info["connected"], info["battery"])


def bt_snapshot():
    """Everything the Bluetooth page shows: dict(ok, error, powered, devices)."""
    show = bluetoothctl("show", timeout=4)
    powered = parse_bt_show(show.out)
    if powered is None:
        return dict(ok=False, error=bt_error(show, "status"), powered=False, devices=[])
    paired = parse_bt_devices(bluetoothctl("devices", "Paired").out) if powered else []
    devices = sorted((bt_device(mac, name) for mac, name in paired), key=lambda d: (not d.connected, d.name.lower()))
    return dict(ok=True, error="", powered=powered, devices=devices)


def bt_power(on):
    result = bluetoothctl("power", "on" if on else "off")
    ok = result.code == 0 and "succeeded" in result.out
    return ok, "" if ok else bt_error(result, "power")


def bt_connect(mac):
    result = bluetoothctl("connect", mac, timeout=30)
    ok = result.code == 0 and "Connection successful" in result.out
    return ok, "" if ok else bt_error(result)


def bt_disconnect(mac):
    result = bluetoothctl("disconnect", mac, timeout=15)
    return result.code == 0, "" if result.code == 0 else "Could not disconnect. Try again."


def bt_forget(mac):
    result = bluetoothctl("remove", mac)
    return result.code == 0, "" if result.code == 0 else "Could not forget this device. Try again."


def bt_scan(seconds=30):
    """Start looking for devices; they show up in bt_found() while this runs. Returns the process (or None)."""
    try:
        return subprocess.Popen(["bluetoothctl", "--timeout", str(seconds), "scan", "on"],
                                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        return None


def bt_found(known=()):
    """Named devices in range that are not paired yet. known = BtDevice list from the last call (keeps icons)."""
    paired = {mac for mac, _ in parse_bt_devices(bluetoothctl("devices", "Paired").out)}
    old = {d.mac: d for d in known}
    found = [old.get(mac) or bt_device(mac, name)
             for mac, name in parse_bt_devices(bluetoothctl("devices").out) if mac not in paired]
    return sorted(found, key=lambda d: d.name.lower())


def bt_pair(mac):
    """Pair, trust (so it reconnects by itself later) and connect. -> (ok, message)"""
    pair = bluetoothctl("--agent=NoInputNoOutput", "pair", mac, timeout=40)
    if not (pair.code == 0 and "Pairing successful" in pair.out) and "AlreadyExists" not in pair.out + pair.err:
        return False, bt_error(pair, "pair")
    bluetoothctl("trust", mac)
    ok, _ = bt_connect(mac)
    return True, "" if ok else "Paired, but could not connect yet. Switch the device on and press Connect."


# ---- Sound (PipeWire) ---------------------------------------------------------------------------

Node = namedtuple("Node", "id name volume muted default")
_NODE = re.compile(r"^([\s│]*?)(\*?)\s*(\d+)\. (.*?)\s*(?:\[vol: ([0-9.]+)( MUTED)?\])?\s*$")
_PORT_COLUMN = 12    # an app's line ends its number before this column; the lines of its ports end later


def parse_wpctl_status(text):
    """`wpctl status` -> dict(sinks=[Node], sources=[Node], streams=[Node]).

    Streams are the apps that are playing; apps that are recording are left out. A stream's volume is not in
    this output (volume 0.0 here): ask `wpctl get-volume` and parse_wpctl_volume for it.
    """
    out = dict(sinks=[], sources=[], streams=[])
    section, part, recording = "", "", set()
    for line in text.splitlines():
        if line and not line[0].isspace():
            section, part = line.strip(), ""
            continue
        head = re.match(r"^\s*[├└]─ (\w[\w ]*):", line)
        if head:
            part = head.group(1)
            continue
        node = _NODE.match(line)
        if section != "Audio" or not node or part not in ("Sinks", "Sources", "Streams"):
            continue
        star, ident, name, volume, muted = node.groups()[1:]
        if part == "Streams" and line.index(".") > _PORT_COLUMN:
            if out["streams"] and re.match(r"\S+\s+< ", name):
                recording.add(out["streams"][-1].id)
            continue
        out[part.lower()].append(Node(int(ident), name.strip(), float(volume or 0), bool(muted), star == "*"))
    out["streams"] = [s for s in out["streams"] if s.id not in recording]
    return out


def parse_wpctl_volume(text):
    """`wpctl get-volume <id>` ('Volume: 0.45 [MUTED]') -> (0.45, True)."""
    found = re.search(r"Volume: ([0-9.]+)( \[MUTED\])?", text)
    return (float(found.group(1)), bool(found.group(2))) if found else (0.0, False)


def wpctl(*args):
    return run(["wpctl"] + list(args), timeout=4)


def sound_snapshot():
    """Everything the Sound page shows: dict(ok, error, sinks, sources, streams)."""
    status = wpctl("status")
    if status.code == MISSING:
        return dict(ok=False, error="Sound tools (PipeWire) are not installed on this laptop.")
    if status.code:
        return dict(ok=False, error="The sound service is not running. Restart the laptop and try again.")
    snap = parse_wpctl_status(status.out)
    streams = []
    for s in snap["streams"]:
        volume, muted = parse_wpctl_volume(wpctl("get-volume", str(s.id)).out)
        streams.append(s._replace(volume=volume, muted=muted))
    snap.update(ok=True, error="", streams=streams)
    return snap


def sound_set_volume(node_id, percent):
    return wpctl("set-volume", str(node_id), "%d%%" % max(0, min(100, round(percent)))).code == 0


def sound_set_mute(node_id, muted):
    return wpctl("set-mute", str(node_id), "1" if muted else "0").code == 0


def sound_set_default(node_id):
    return wpctl("set-default", str(node_id)).code == 0


def _test_tone(path):
    """A short two-note chime, first in the left speaker, then in the right."""
    rate, frames = 44100, bytearray()
    for side, pitch in ((0, 660.0), (1, 880.0)):
        for n in range(int(rate * 0.45)):
            t = n / rate
            fade = min(1.0, t / 0.02) * math.exp(-5 * t)
            sample = int(12000 * fade * math.sin(2 * math.pi * pitch * t))
            frames += struct.pack("<hh", sample if side == 0 else 0, sample if side == 1 else 0)
    with wave.open(path, "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes(bytes(frames))


def sound_test():
    """Play the test chime on the current output. -> (ok, message)"""
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "sasy-test-sound.wav")
    try:
        _test_tone(path)
    except OSError:
        return False, "Could not prepare the test sound."
    for player in (["pw-play"], ["canberra-gtk-play", "-f"]):
        if shutil.which(player[0]):
            ok = run(player + [path], timeout=8).code == 0
            return ok, "" if ok else "The test sound could not be played. Check that an output is chosen."
    return False, "No sound player was found (pw-play comes with PipeWire)."


# ---- shared look of the Wi-Fi, Bluetooth and Sound settings pages --------------------------------

PAGE_CSS = """
.problem { color: %(warn)s; }
.net-list { padding: 6px; }
.net-list row { padding: 10px 12px; }
.net-line { min-height: 30px; }
.net-name { font-size: 14px; font-weight: 500; }
.net-icon { color: %(mut)s; }
.net-button { padding: 5px 12px; }
.net-list row:focus, .net-button:focus, .net-pick:focus {
    outline: 2px solid alpha(%(accent)s, 0.75); outline-offset: -2px; -gtk-outline-radius: 12px; }
.net-pick { padding: 9px 10px; }
"""
_css = None


def page_css():
    """Load PAGE_CSS next to the shared look (once), and again whenever the theme changes."""
    global _css
    if _css:
        return
    from gi.repository import Gdk, Gio, GLib, Gtk
    from sasy import ui
    provider = Gtk.CssProvider()

    def load():
        provider.load_from_data((PAGE_CSS % ui.colors()).encode())
        return False

    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), provider,
                                             Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1)
    monitor = Gio.File.new_for_path(ui.THEME_FILE).monitor_file(Gio.FileMonitorFlags.NONE, None)
    monitor.connect("changed", lambda *_: GLib.timeout_add(150, load) and None)
    _css = (provider, monitor)
    load()


def icon(name, size=18):
    from gi.repository import Gtk
    from sasy import ui
    image = Gtk.Image.new_from_icon_name(name, Gtk.IconSize.MENU)
    image.set_pixel_size(size)
    return ui.add_class(image, "net-icon")


def switch_card(icon_name, title):
    """The card on top of a page: icon, name, one line of status, on/off switch. -> (card, status, switch)"""
    from gi.repository import Gtk
    from sasy import ui
    card = ui.add_class(Gtk.Box(spacing=14), "card")
    card.add(icon(icon_name, 22))
    text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2, valign=Gtk.Align.CENTER)
    text.add(ui.label(title, "net-name"))
    status = ui.label("Checking", "hint", wrap=True)
    text.add(status)
    card.pack_start(text, True, True, 0)
    switch = Gtk.Switch(valign=Gtk.Align.CENTER)
    switch.set_tooltip_text("Turn %s on or off" % title)
    card.pack_end(switch, False, False, 0)
    return card, status, switch


def titled(title, body, button=None):
    """A small grey title (and an optional button on its right) above a card or list."""
    from gi.repository import Gtk
    from sasy import ui
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
    head = Gtk.Box(spacing=12)
    head.pack_start(ui.label(title, "group-title"), True, True, 0)
    if button is not None:
        head.pack_end(button, False, False, 0)
    box.add(head)
    box.add(body)
    return box
