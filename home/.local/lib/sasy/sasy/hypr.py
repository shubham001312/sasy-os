"""Talk to Hyprland 0.57 (Lua config). Dispatchers are Lua expressions, e.g. 'hl.dsp.window.close()'."""
import glob
import json
import os
import socket
import subprocess


def _socket(name):
    base = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hypr")
    path = os.path.join(base, os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""), name)
    if not os.path.exists(path):
        found = glob.glob(os.path.join(base, "*", name))
        path = found[0] if found else path
    return path


def query(what):
    """hyprctl -j <what> without starting a process. e.g. query('clients'), query('activewindow'). [] on failure."""
    try:
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(1)
            s.connect(_socket(".socket.sock"))
            s.sendall(("j/" + what).encode())
            data = b""
            while True:
                part = s.recv(65536)
                if not part:
                    break
                data += part
        return json.loads(data.decode("utf-8", "replace"))
    except (OSError, ValueError):
        return []


def dispatch(expr):
    """Run a dispatcher, e.g. dispatch('hl.dsp.focus({ window = "address:0x..." })'). True if Hyprland said ok."""
    try:
        out = subprocess.run(["hyprctl", "dispatch", expr], capture_output=True, text=True, timeout=2)
        return out.stdout.strip() == "ok"
    except (OSError, subprocess.SubprocessError):
        return False


def eval_lua(code):
    """Run Lua in the live config, e.g. eval_lua('hl.config({ ["decoration.rounding"] = 12 })')."""
    try:
        out = subprocess.run(["hyprctl", "eval", code], capture_output=True, text=True, timeout=2)
        return out.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def listen(on_event):
    """Call on_event(name, data) for every Hyprland event (needs a running GLib main loop).

    Events look like 'activewindowv2>>ADDRESS', 'openwindow>>...', 'closewindow>>...', 'workspace>>NAME'.
    """
    from gi.repository import GLib
    sock = socket.socket(socket.AF_UNIX)
    sock.connect(_socket(".socket2.sock"))
    sock.setblocking(False)

    def ready(_fd, condition):
        if condition & GLib.IO_HUP:
            return False
        try:
            data = sock.recv(65536).decode("utf-8", "replace")
        except OSError:
            return True
        for line in data.splitlines():
            name, _, rest = line.partition(">>")
            on_event(name, rest)
        return bool(data)

    GLib.io_add_watch(sock.fileno(), GLib.IO_IN | GLib.IO_HUP, ready)
    return sock
