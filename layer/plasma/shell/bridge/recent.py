#!/usr/bin/env python3
# Recent files for the Sasy start menu ("Recommended"): reads the lists apps already keep
# (~/.local/share/recently-used.xbel and KDE's RecentDocuments), keeps files that still exist,
# newest first. Prints one JSON list: [{"name", "path", "time"}]. Reads only; changes nothing.
import json, os, sys, glob
from urllib.parse import unquote, urlparse
from datetime import datetime
import xml.etree.ElementTree as ET

home = os.path.expanduser("~")
seen = {}

def add(path, when):
    if not path or not os.path.isfile(path):
        return
    if path not in seen or when > seen[path]:
        seen[path] = when

try:
    for b in ET.parse(os.path.join(home, ".local/share/recently-used.xbel")).getroot().iter("bookmark"):
        href = b.get("href", "")
        if not href.startswith("file://"):
            continue
        stamp = b.get("visited") or b.get("modified") or b.get("added") or ""
        try:
            when = datetime.fromisoformat(stamp.replace("Z", "+00:00")).timestamp()
        except ValueError:
            when = 0
        add(unquote(urlparse(href).path), when)
except (OSError, ET.ParseError):
    pass

for f in glob.glob(os.path.join(home, ".local/share/RecentDocuments/*.desktop")):
    try:
        for line in open(f, encoding="utf-8", errors="ignore"):
            if line.startswith("URL="):
                u = line[4:].strip()
                p = unquote(urlparse(u).path) if u.startswith("file://") else u
                add(p, os.path.getmtime(f))
                break
    except OSError:
        pass

items = sorted(seen.items(), key=lambda kv: kv[1], reverse=True)[: int(sys.argv[1]) if len(sys.argv) > 1 else 8]
print(json.dumps([{"name": os.path.basename(p), "path": p, "time": int(t)} for p, t in items]))
