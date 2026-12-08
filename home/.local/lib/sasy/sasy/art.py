"""Cover pictures for the now-playing views (control panel, notch)."""
import glob
import hashlib
import os
import threading

from gi.repository import GdkPixbuf, GLib

from sasy import store

ART_LIMIT = 5 * 1024 * 1024
ART_KEEP = 40


def load_art(url, done):
    """Hand done(url, path) a picture file for the cover at `url`: a file, or a web picture that is downloaded
    once and kept. path is None when there is no usable picture."""
    def work():
        import http.client      # imported here: they are slow to load and only needed for a web cover
        import urllib.request
        path = None
        try:
            if url.startswith("file://"):
                path = GLib.filename_from_uri(url)[0]
            elif url.startswith(("http://", "https://")):
                path = store.data_path("art", hashlib.sha1(url.encode()).hexdigest())
                if not os.path.exists(path):
                    with urllib.request.urlopen(url, timeout=5) as reply:
                        data = reply.read(ART_LIMIT + 1)
                    if len(data) > ART_LIMIT:
                        raise ValueError("cover too large")
                    with open(path + ".part", "wb") as f:
                        f.write(data)
                    os.replace(path + ".part", path)
                    kept = sorted(glob.glob(os.path.join(os.path.dirname(path), "*")), key=os.path.getmtime)
                    for old in kept[:-ART_KEEP]:
                        os.remove(old)
            if path and GdkPixbuf.Pixbuf.get_file_info(path)[0] is None:
                path = None
        except (OSError, ValueError, GLib.Error, http.client.HTTPException):
            path = None
        GLib.idle_add(done, url, path)
    threading.Thread(target=work, daemon=True).start()
