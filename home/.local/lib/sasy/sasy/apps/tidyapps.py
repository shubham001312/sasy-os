"""Keep the app search clean: hide entries that cannot open, and helper tools nobody launches by hand.

`sasy-tidy-apps` looks at every app entry the search would show. It hides one by writing a small file with
the same name into ~/.local/share/applications that says NoDisplay=true (the system file is not touched).
Files it wrote carry X-Sasy-Tidy=true; it removes those again when the reason is gone (the program got
installed), and it never changes a file you made yourself. `sasy-tidy-apps --list` only prints what it would hide.
"""
import configparser
import glob
import os
import shlex
import shutil
import sys

MARK = "X-Sasy-Tidy"
OWN = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "applications")

# Helper tools that come with other packages and are not meant to be opened from a launcher.
JUNK = {
    "avahi-discover", "bssh", "bvnc", "qv4l2", "qvidcap", "lstopo", "lstopo-no-graphics", "hwloc-ls",
    "jconsole", "jshell", "electron", "uuctl", "org.freedesktop.IBus.Setup", "ibus-setup", "xgps", "xgpsspeed",
    "kitty-open", "nm-applet", "xdg-desktop-portal-gtk", "org.freedesktop.Xwayland", "Xwayland",
    "xwaylandvideobridge", "polkit-gnome-authentication-agent-1", "gcr-prompter",
    # developer tools and second copies that only crowd Launchpad
    "assistant", "linguist", "designer", "qdbusviewer", "cmake-gui", "xfce4-about", "thunar-bulk-rename",
    "thunar-settings", "kdesystemsettings", "pavucontrol-qt",
    # Sasy has its own Settings app; Plasma's is opened from Settings > Advanced
    "systemsettings",
}


# Clean, Mac-style names in Launchpad, search and the dock. A copy of the entry with the new name goes into
# ~/.local/share/applications (marked X-Sasy-Rename); the system file is not touched.
RENAME_MARK = "X-Sasy-Rename"
RENAMES = {
    "kitty": "Terminal",
    "org.kde.dolphin": "Files",
    "org.pulseaudio.pavucontrol": "Sound",
    "org.kde.kcalc": "Calculator",
    "org.kde.kate": "Text Editor",
    "org.kde.gwenview": "Photos",
    "org.kde.okular": "Preview",
    "org.kde.ark": "Archive Utility",
    "mpv": "Videos",
    "com.obsproject.Studio": "Screen Recorder",
    "code-oss": "VS Code",
    "re.fossplant.songrec": "Song Finder",
    "org.kde.discover": "App Store",
    "org.kde.kamoso": "Camera",
    "com.usebottles.bottles": "Windows Apps",
    "org.kde.filelight": "Disk Usage",
    "nvidia-settings": "NVIDIA Settings",
    "btop": "Activity Monitor",
    "nvtop": "GPU Monitor",
}


def data_dirs():
    dirs = (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    dirs += [os.path.expanduser("~/.local/share/flatpak/exports/share"), "/var/lib/flatpak/exports/share"]
    return [os.path.join(d, "applications") for d in dirs if d]


def read(path):
    parser = configparser.RawConfigParser(strict=False, interpolation=None)
    parser.optionxform = str
    try:
        parser.read(path, encoding="utf-8")
        return dict(parser["Desktop Entry"])
    except (configparser.Error, KeyError, UnicodeDecodeError, OSError):
        return None


def program(command):
    """The program an Exec= line starts, skipping env, its options and VAR=x prefixes."""
    try:
        words = shlex.split(command)
    except ValueError:
        words = command.split()
    while words:
        word = words.pop(0)
        if word in ("-u", "--unset", "-C", "--chdir") and words:
            words.pop(0)  # the option's value
        elif not (word == "env" or word.startswith("-") or ("=" in word and not word.startswith("/"))):
            return word
    return ""


def found(name):
    return bool(name) and (os.access(name, os.X_OK) if name.startswith("/") else shutil.which(name) is not None)


def reason(app_id, entry):
    """Why this entry should not be in the search, or None if it is fine."""
    if entry.get("Type", "Application") != "Application":
        return "not an app"
    if app_id in JUNK:
        return "helper tool"
    try_exec = entry.get("TryExec", "")
    if try_exec and not found(try_exec):
        return "program not installed (%s)" % try_exec
    exe = program(entry.get("Exec", ""))
    if not exe:
        return "nothing to start"
    if exe not in ("flatpak", "gtk-launch", "sh", "bash") and not found(exe):
        return "program not installed (%s)" % exe
    return None


def visible(entry):
    return entry.get("NoDisplay", "false").lower() != "true" and entry.get("Hidden", "false").lower() != "true"


def scan():
    """Yields (app_id, path of the entry the search uses, entry), the first one found winning, like the search."""
    seen = set()
    for directory in [OWN] + data_dirs():
        for path in sorted(glob.glob(os.path.join(directory, "*.desktop"))):
            app_id = os.path.basename(path)[:-len(".desktop")]
            if app_id in seen:
                continue
            seen.add(app_id)
            entry = read(path)
            if entry is not None:
                yield app_id, path, entry


def system_entry(app_id):
    for directory in data_dirs():
        path = os.path.join(directory, app_id + ".desktop")
        if os.path.exists(path):
            return read(path)
    return None


def hidden_copy(path):
    """The whole original entry (so "open with" still works) with NoDisplay=true and our mark added."""
    out, main_section = [], False
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            head = line.strip()
            if head.startswith("["):
                main_section = head == "[Desktop Entry]"
                out.append(line if line.endswith("\n") else line + "\n")
                if main_section:
                    out.append("NoDisplay=true\n%s=true\n" % MARK)
                continue
            if main_section and head.split("=", 1)[0].strip() in ("NoDisplay", MARK):
                continue
            out.append(line if line.endswith("\n") else line + "\n")
    return "".join(out)


def renamed_copy(path, name):
    """The whole original entry with Name= (and its translations) set to the Sasy name, plus our mark."""
    out, main_section = [], False
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            head = line.strip()
            if head.startswith("["):
                main_section = head == "[Desktop Entry]"
                out.append(line if line.endswith("\n") else line + "\n")
                if main_section:
                    out.append("Name=%s\n%s=true\n" % (name, RENAME_MARK))
                continue
            key = head.split("=", 1)[0].strip()
            if main_section and (key == "Name" or key.startswith("Name[") or key == RENAME_MARK):
                continue
            out.append(line if line.endswith("\n") else line + "\n")
    return "".join(out)


def rename(dry):
    """Write or refresh the renamed copies; drop copies whose app is gone or no longer in RENAMES."""
    done = []
    for path in glob.glob(os.path.join(OWN, "*.desktop")):
        entry = read(path) or {}
        if entry.get(RENAME_MARK) != "true":
            continue
        app_id = os.path.basename(path)[:-len(".desktop")]
        if app_id not in RENAMES or system_entry(app_id) is None:
            if not dry:
                os.remove(path)
    for app_id, name in RENAMES.items():
        own = os.path.join(OWN, app_id + ".desktop")
        mine = read(own) if os.path.exists(own) else None
        if mine is not None and mine.get(RENAME_MARK) != "true":
            continue  # a file he made himself (or a hidden copy): leave it
        src = None
        for directory in data_dirs():
            p = os.path.join(directory, app_id + ".desktop")
            if os.path.exists(p):
                src = p
                break
        if src is None or not visible(read(src) or {}):
            continue
        text = renamed_copy(src, name)
        if mine is None or open(own, encoding="utf-8", errors="replace").read() != text:
            done.append((app_id, name))
            if not dry:
                os.makedirs(OWN, exist_ok=True)
                with open(own, "w") as f:
                    f.write(text)
    return done


def main():
    dry = "--list" in sys.argv[1:]
    hidden, shown = [], []
    # 1. our own old overrides: drop the ones whose reason is gone
    for path in glob.glob(os.path.join(OWN, "*.desktop")):
        entry = read(path) or {}
        if entry.get(MARK) != "true":
            continue
        app_id = os.path.basename(path)[:-len(".desktop")]
        original = system_entry(app_id)
        if original is None or not visible(original) or reason(app_id, original) is None:
            shown.append(app_id)
            if not dry:
                os.remove(path)
    # 2. hide what the search would show but cannot or should not open
    for app_id, path, entry in scan():
        if path.startswith(OWN + os.sep) or not visible(entry):
            continue
        why = reason(app_id, entry)
        if why:
            hidden.append((app_id, entry.get("Name", app_id), why))
            if not dry:
                os.makedirs(OWN, exist_ok=True)
                with open(os.path.join(OWN, app_id + ".desktop"), "w") as f:
                    f.write(hidden_copy(path))
    for app_id, name, why in hidden:
        print("%s %s: %s" % ("would hide" if dry else "hidden", name, why))
    for app_id in shown:
        print("%s %s again" % ("would show" if dry else "showing", app_id))
    for app_id, name in rename(dry):
        print("%s %s as %s" % ("would name" if dry else "named", app_id, name))
    if not hidden and not shown:
        print("app search is already tidy")
