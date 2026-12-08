# Sasy screenshot: shot.py x y w h (logical px) -> ~/Pictures/Screenshots/Screenshot_<time>.png via KWin
# ScreenShot2, copied to the clipboard. Prints the file path.
import os, sys, threading, subprocess
from gi.repository import Gio, GLib
import time
x, y, w, h = map(int, sys.argv[1:5])
d = os.path.join(os.path.expanduser("~"), "Pictures", "Screenshots"); os.makedirs(d, exist_ok=True)
out = os.path.join(d, time.strftime("Screenshot_%Y-%m-%d_%H-%M-%S.png"))
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
r, wfd = os.pipe()
fdl = Gio.UnixFDList.new(); idx = fdl.append(wfd); os.close(wfd)
buf = bytearray()
def rd():
    with os.fdopen(r, "rb") as f:
        while (c := f.read(1 << 20)): buf.extend(c)
t = threading.Thread(target=rd); t.start()
res = bus.call_with_unix_fd_list_sync("org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2", "CaptureArea",
    GLib.Variant("(iiuua{sv}h)", (x, y, w, h, {"native-resolution": GLib.Variant("b", True)}, idx)), None, 0, 5000, fdl, None)
del fdl
t.join(5)
m = res[0][0]
fmt = {16: "RGBA", 17: "RGBA", 18: "RGBA", 4: "BGRA", 5: "BGRA", 6: "BGRA"}[m["format"]]
W, H, stride = m["width"], m["height"], m["stride"]
rows = b"".join(bytes(buf[i*stride:i*stride + W*4]) for i in range(H))
subprocess.run(["magick", "-size", f"{W}x{H}", "-depth", "8", f"{fmt.lower()}:-", "-alpha", "off", out], input=rows, check=True)
with open(out, "rb") as f:
    subprocess.run(["wl-copy", "-t", "image/png"], stdin=f)
print(out, flush=True)
