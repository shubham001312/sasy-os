"""Settings and data files. Everything lives under ~/.config/sasy (settings) and ~/.local/share/sasy (data)."""
import json
import os
import tempfile

CONFIG = os.path.join(os.path.expanduser("~"), ".config", "sasy")
DATA = os.path.join(os.path.expanduser("~"), ".local", "share", "sasy")


def _write(path, text, mode):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp-")
    try:
        os.fchmod(fd, mode)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp, path)          # atomic: a crash never leaves a half-written file
    except BaseException:
        try:
            os.remove(tmp)
        except OSError:
            pass
        raise


def load(name, default=None):
    """Read ~/.config/sasy/<name>.json. Returns `default` if it is missing or broken."""
    try:
        with open(os.path.join(CONFIG, name + ".json"), encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {} if default is None else default


def save(name, data):
    """Write ~/.config/sasy/<name>.json."""
    _write(os.path.join(CONFIG, name + ".json"), json.dumps(data, indent=2, ensure_ascii=False) + "\n", 0o644)


def load_secret(name):
    """Read a secret (for example an API key) from ~/.config/sasy/secrets/<name>. '' if not set."""
    try:
        with open(os.path.join(CONFIG, "secrets", name), encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def save_secret(name, value):
    """Store a secret readable only by this user (file mode 600). Never log or print the value."""
    folder = os.path.join(CONFIG, "secrets")
    os.makedirs(folder, mode=0o700, exist_ok=True)
    os.chmod(folder, 0o700)
    _write(os.path.join(folder, name), value.strip() + "\n", 0o600)


def data_path(*parts):
    """A path under ~/.local/share/sasy, with its folder created."""
    path = os.path.join(DATA, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path
