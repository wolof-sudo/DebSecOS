#!/usr/bin/env python3
"""debsecos-winapps – run Windows programs like any other app (docs/windows-apps.md).

Each Windows program gets its own Bottles "bottle" (a separate Wine prefix) inside the
Bottles Flatpak. The user never sees Bottles or Wine: after one short confirmation the
program opens, installers run silently where their type allows it, and installed programs
show up in the launcher and dock with their own name and icon.

Subcommands
  open FILE                 handler for .exe/.msi (what a double-click calls)
  launch NAME [--exe P | --lnk P]
  list [--json]             apps with their settings (for the Windows apps page)
  set NAME network on|off
  share NAME add|remove DIR
  reset NAME                fresh bottle, same settings
  delete NAME               bottle, launcher entries and settings go
"""
import datetime
import gettext
import hashlib
import json
import os
import re
import shlex
import shutil
import struct
import subprocess
import sys
import tempfile
import time

_ = gettext.translation("debsecos", fallback=True).gettext

FLATPAK_ID = "com.usebottles.bottles"
HOME = os.path.expanduser("~")
DATA = os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local/share")), "debsecos/winapps")
STATE = os.path.join(DATA, "state.json")
LOGS = os.path.join(DATA, "logs")
ICONS = os.path.join(DATA, "icons")
APPS_DIR = os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local/share")), "applications")
BOTTLES_ROOT = os.environ.get(
    "DEBSECOS_BOTTLES_ROOT", os.path.join(HOME, ".var/app", FLATPAK_ID, "data/bottles/bottles"))
SHELL_PATH = "/usr/share/debsecos/shell"
SYSTEM_OVERRIDE = "/var/lib/flatpak/overrides/" + FLATPAK_ID
CRASH_SECONDS = 10        # a non-zero exit this early counts as "does not run"
ENTRY_PREFIX = "debsecos-winapp-"
CATEGORY = "X-DebSecOS-Windows"
STARTMENU_DIRS = (
    "drive_c/ProgramData/Microsoft/Windows/Start Menu/Programs",
    "drive_c/users/{user}/AppData/Roaming/Microsoft/Windows/Start Menu/Programs",
    "drive_c/users/{user}/Desktop",
    "drive_c/users/Public/Desktop",
)
SKIP_LNK = re.compile(r"(uninstall|deinstall|readme|help|manual|website|license|support|update)", re.I)


# ---------------------------------------------------------------- state

def load_state():
    try:
        with open(STATE, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {"apps": {}}


def save_state(state):
    os.makedirs(DATA, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=DATA)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(state, f, indent=1)
    os.replace(tmp, STATE)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def find_by_hash(state, digest):
    for name, app in state["apps"].items():
        if digest in app.get("hashes", []):
            return name
    return None


# ---------------------------------------------------------------- reading the program

def pe_info(path):
    """Product name and installer kind from the PE file. Works without pefile (kind only)."""
    info = {"product": None, "installer": None}
    try:
        with open(path, "rb") as f:
            head = f.read(4 << 20)
            f.seek(max(0, os.path.getsize(path) - (4 << 20)))
            tail = f.read()
    except OSError:
        return info
    blob = head + tail
    if path.lower().endswith(".msi") or head[:8] == b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1":
        info["installer"] = "msi"
    elif b"Nullsoft" in blob or b"NullsoftInst" in blob:
        info["installer"] = "nsis"
    elif b"Inno Setup" in blob:
        info["installer"] = "inno"
    try:
        import pefile
        pe = pefile.PE(path, fast_load=True)
        pe.parse_data_directories([pefile.DIRECTORY_ENTRY["IMAGE_DIRECTORY_ENTRY_RESOURCE"]])
        for fi in getattr(pe, "FileInfo", []) or []:
            for entry in fi:
                for table in getattr(entry, "StringTable", []):
                    s = {k.decode(errors="ignore"): v.decode(errors="ignore") for k, v in table.entries.items()}
                    name = s.get("ProductName") or s.get("FileDescription")
                    if name and name.strip():
                        info["product"] = name.strip()
                        return info
    except Exception:  # pefile missing or not a PE file: name comes from the file name
        pass
    return info


def looks_like_installer(path, kind):
    return bool(kind) or bool(re.search(r"(setup|install)", os.path.basename(path), re.I))


def display_name(path, product=None):
    if product and not re.search(r"(setup|install)", product, re.I):
        return product[:48]
    stem = os.path.splitext(os.path.basename(path))[0]
    stem = re.sub(r"(?i)(setup|installer|install|x64|x86|win64|win32|amd64|portable)", " ", stem)
    words = [t for t in re.split(r"[\s_-]+", stem) if t]
    while words and re.fullmatch(r"(?i)v?\d[\w.]*", words[-1]):    # trailing version parts
        words.pop()
    stem = " ".join(words).strip(" .-")
    return (stem or _("Windows app"))[:48]


def bottle_name(display, digest):
    slug = re.sub(r"[^A-Za-z0-9]+", "-", display).strip("-")[:32] or "App"
    return f"{slug}-{digest[:6]}"


def silent_args(kind):
    """Switches that run an installer without its wizard. None = run it as is."""
    return {
        "nsis": ["/S"],
        "inno": ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/SP-"],
    }.get(kind)


def extract_icon(exe, out_png):
    """Biggest icon of the .exe as PNG (icoutils). Returns the path or None."""
    if not (shutil.which("wrestool") and shutil.which("icotool")) or not os.path.isfile(exe):
        return None
    with tempfile.TemporaryDirectory() as tmp:
        ico = os.path.join(tmp, "app.ico")
        r = subprocess.run(["wrestool", "-x", "-t", "14", "-o", ico, exe], capture_output=True, check=False)
        if r.returncode != 0 or not os.path.exists(ico):
            # wrestool writes one file per group when -o is a directory
            subprocess.run(["wrestool", "-x", "-t", "14", "-o", tmp, exe], capture_output=True, check=False)
            icos = sorted((os.path.join(tmp, f) for f in os.listdir(tmp) if f.endswith(".ico")),
                          key=os.path.getsize, reverse=True)
            if not icos:
                return None
            ico = icos[0]
        subprocess.run(["icotool", "-x", "-o", tmp, ico], capture_output=True, check=False)
        pngs = [os.path.join(tmp, f) for f in os.listdir(tmp) if f.endswith(".png")]
        if not pngs:
            return None
        best = max(pngs, key=lambda p: (_png_size(p), os.path.getsize(p)))
        os.makedirs(os.path.dirname(out_png), exist_ok=True)
        shutil.copy(best, out_png)
        return out_png


def _png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return struct.unpack(">I", head[16:20])[0] if head[:8] == b"\x89PNG\r\n\x1a\n" else 0


# ---------------------------------------------------------------- .lnk files

def lnk_target(path):
    """Local target path of a Windows shortcut (MS-SHLLINK), e.g. 'C:\\Program Files\\A\\a.exe'."""
    try:
        with open(path, "rb") as f:
            data = f.read(1 << 16)
    except OSError:
        return None
    if len(data) < 0x4C or struct.unpack_from("<I", data, 0)[0] != 0x4C:
        return None
    flags = struct.unpack_from("<I", data, 0x14)[0]
    pos = 0x4C
    if flags & 0x01:                                    # HasLinkTargetIDList
        pos += 2 + struct.unpack_from("<H", data, pos)[0]
    if not flags & 0x02:                                # HasLinkInfo
        return None
    info = pos
    header_size = struct.unpack_from("<I", data, info + 4)[0]
    if header_size >= 0x24:                             # unicode path present
        off = struct.unpack_from("<I", data, info + 0x1C)[0]
        if off:
            end = data.find(b"\x00\x00", info + off)
            while end != -1 and (end - info - off) % 2:
                end = data.find(b"\x00\x00", end + 1)
            if end != -1:
                return data[info + off:end].decode("utf-16-le", errors="ignore")
    off = struct.unpack_from("<I", data, info + 0x10)[0]
    end = data.find(b"\x00", info + off)
    return data[info + off:end].decode("cp1252", errors="ignore") if off and end != -1 else None


def windows_to_host(prefix, winpath):
    if not winpath or not re.match(r"^[A-Za-z]:\\", winpath):
        return None
    drive = winpath[0].lower()
    rel = winpath[3:].replace("\\", "/")
    base = os.path.join(prefix, f"drive_{drive}")
    # Wine paths are case-insensitive; resolve each part case-insensitively
    cur = base
    for part in [p for p in rel.split("/") if p]:
        if not os.path.isdir(cur):
            return None
        match = next((e for e in os.listdir(cur) if e.lower() == part.lower()), None)
        if match is None:
            return None
        cur = os.path.join(cur, match)
    return cur


def startmenu_links(prefix):
    found = set()
    users = ["*"]
    udir = os.path.join(prefix, "drive_c/users")
    if os.path.isdir(udir):
        users = os.listdir(udir)
    for tmpl in STARTMENU_DIRS:
        for user in users:
            d = os.path.join(prefix, tmpl.format(user=user))
            for root, _dirs, files in os.walk(d):
                for f in files:
                    if f.lower().endswith(".lnk"):
                        found.add(os.path.join(root, f))
    return found


# ---------------------------------------------------------------- launcher entries

def _desktop_quote(arg):
    if re.search(r'[\s"`$\\\'<>~|&;*?#()]', arg) or arg == "":
        arg = '"' + re.sub(r'(["`$\\])', r"\\\1", arg) + '"'
    return arg.replace("%", "%%")


def write_entry(name, title, exe_host, icon, wm_class):
    os.makedirs(APPS_DIR, exist_ok=True)
    slug = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-") or "app"
    entry_id = f"{ENTRY_PREFIX}{name.lower()}-{slug}"
    exec_line = " ".join(_desktop_quote(a) for a in ["debsecos-winapps", "launch", name, "--exe", exe_host])
    text = (
        "[Desktop Entry]\nType=Application\n"
        f"Name={title}\nExec={exec_line}\nIcon={icon or 'debsecos-windows-app'}\n"
        f"StartupWMClass={wm_class}\nCategories={CATEGORY};\nTerminal=false\n"
    )
    path = os.path.join(APPS_DIR, entry_id + ".desktop")
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return entry_id


def remove_entries(app):
    for entry in app.get("entries", []):
        try:
            os.remove(os.path.join(APPS_DIR, entry + ".desktop"))
        except OSError:
            pass
    app["entries"] = []


def add_entry_for_exe(name, app, exe_host, title=None):
    digest = hashlib.sha256(exe_host.encode()).hexdigest()[:10]
    icon = extract_icon(exe_host, os.path.join(ICONS, f"{name}-{digest}.png"))
    title = title or display_name(exe_host, pe_info(exe_host)["product"])
    entry = write_entry(name, title, exe_host, icon, os.path.basename(exe_host).lower())
    if entry not in app.setdefault("entries", []):
        app["entries"].append(entry)
    if exe_host not in app.setdefault("programs", []):
        app["programs"].append(exe_host)
    return entry


# ---------------------------------------------------------------- Bottles

def prefix_of(name):
    return os.path.join(BOTTLES_ROOT, name)


def cli(args, app=None, log=None):
    """bottles-cli inside the Flatpak, with this app's network and folder permissions."""
    override = os.environ.get("DEBSECOS_BOTTLES_CLI")      # tests: a fake bottles-cli
    if override:
        cmd = shlex.split(override) + args
    else:
        cmd = ["flatpak", "run", "--command=bottles-cli"]
        if app is not None and not app.get("network", True):
            cmd.append("--unshare=network")
        for share in (app or {}).get("shares", []):
            cmd.append(f"--filesystem={share}")
        for extra in (app or {}).get("_run_shares", []):
            cmd.append(f"--filesystem={extra}:ro")
        cmd += [FLATPAK_ID] + args
    out = open(log, "a", encoding="utf-8") if log else subprocess.DEVNULL
    try:
        return subprocess.Popen(cmd, stdout=out, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
    finally:
        if log:
            out.close()


def ensure_bottles(log):
    """Bottles comes preinstalled on the ISO; install it on demand if it is missing."""
    if os.environ.get("DEBSECOS_BOTTLES_CLI"):
        return True
    if subprocess.run(["flatpak", "info", FLATPAK_ID], capture_output=True, check=False).returncode == 0:
        return True
    # A user install does not see the system override, so the same sandbox rules go here too
    override = os.path.join(HOME, ".local/share/flatpak/overrides", FLATPAK_ID)
    os.makedirs(os.path.dirname(override), exist_ok=True)
    if not os.path.exists(override) and os.path.exists(SYSTEM_OVERRIDE):
        shutil.copy(SYSTEM_OVERRIDE, override)
    with open(log, "a", encoding="utf-8") as out:
        return subprocess.run(["flatpak", "install", "--user", "--noninteractive", "flathub", FLATPAK_ID],
                              stdout=out, stderr=subprocess.STDOUT, check=False).returncode == 0


def run_wait(args, app=None, log=None):
    return cli(args, app, log).wait()


def bottle_busy(name):
    """True while any process of this bottle runs (seen from the host via /proc)."""
    needle = f"WINEPREFIX={prefix_of(name)}".encode()
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            with open(f"/proc/{pid}/environ", "rb") as f:
                env = f.read()
        except OSError:
            continue
        if needle in env.split(b"\0") or needle + b"/" in env.split(b"\0"):
            return True
    return False


def wait_idle(name, timeout=6 * 3600, poll=2.0):
    start = time.monotonic()
    while time.monotonic() - start < timeout and bottle_busy(name):
        time.sleep(poll)


# ---------------------------------------------------------------- talking to the user

def _shell_ipc(*args):
    if not shutil.which("quickshell"):
        return False
    r = subprocess.run(["quickshell", "ipc", "-p", SHELL_PATH, "call", *args],
                       capture_output=True, check=False, timeout=10)
    return r.returncode == 0


def ask(title, body, actions, timeout=600):
    """Shows a DebSecOS prompt and returns the chosen action id, or None."""
    if os.environ.get("DEBSECOS_WINAPPS_ANSWER") is not None:     # tests / scripted use
        return os.environ["DEBSECOS_WINAPPS_ANSWER"] or None
    runtime = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    fifo = os.path.join(runtime, f"debsecos-prompt-{os.getpid()}")
    os.mkfifo(fifo, 0o600)
    try:
        spec = json.dumps({"title": title, "body": body, "actions": actions, "reply": fifo})
        if _shell_ipc("prompt", "ask", spec):
            fd = os.open(fifo, os.O_RDONLY | os.O_NONBLOCK)
            import select
            with os.fdopen(fd) as f:
                deadline = time.monotonic() + timeout
                while time.monotonic() < deadline:
                    ready, _w, _x = select.select([f], [], [], 1.0)
                    if ready:
                        line = f.readline().strip()
                        if line:
                            return line or None
                return None
    finally:
        os.unlink(fifo)
    if shutil.which("zenity"):                                    # shell not running
        primary = next(a for a in actions if a.get("primary"))
        r = subprocess.run(["zenity", "--question", "--title", title, "--text", body,
                            "--ok-label", primary["label"], "--cancel-label", _("Cancel")], check=False)
        return primary["id"] if r.returncode == 0 else None
    print(f"{title}\n{body}", file=sys.stderr)
    return None


def busy(text):
    _shell_ipc("prompt", "busy", text)


def idle():
    _shell_ipc("prompt", "idle")


def tell_crash(name, title, log):
    choice = ask(
        _("%s doesn't run here") % title,
        _("Some Windows programs only work on Windows. A Linux app that does the same job is often the better choice."),
        [{"id": "alternatives", "label": _("Find a Linux app"), "primary": True},
         {"id": "details", "label": _("Details")},
         {"id": "close", "label": _("Close")}])
    if choice == "alternatives":
        query = re.sub(r"\s+", "+", title)
        subprocess.Popen(["xdg-open", f"https://flathub.org/apps/search?q={query}"])
    elif choice == "details":
        subprocess.Popen(["xdg-open", log])


# ---------------------------------------------------------------- commands

def cmd_open(path):
    path = os.path.realpath(path)
    if not os.path.isfile(path):
        print(f"not a file: {path}", file=sys.stderr)
        return 1
    state = load_state()
    digest = sha256(path)
    name = find_by_hash(state, digest)
    if name:                                   # known file: no question, no new bottle
        programs = state["apps"][name].get("programs", [])
        if state["apps"][name].get("installer") and programs:
            return cmd_launch(name, exe=programs[0], state=state)   # installed already: open the app
        return cmd_launch(name, exe=path, state=state)

    info = pe_info(path)
    title = display_name(path, info["product"])
    installer = looks_like_installer(path, info["installer"])
    folder = os.path.dirname(path).replace(HOME, "~", 1)
    # The one confirmation (security): which program, from where. Nothing else.
    choice = ask(
        _("Open %s?") % title,
        _("Windows program from %s. It runs separately from your files.") % folder,
        [{"id": "open", "label": _("Open"), "primary": True}, {"id": "cancel", "label": _("Cancel")}])
    if choice != "open":
        return 0

    name = bottle_name(title, digest)
    app = {"title": title, "env": "application", "network": True, "shares": [],
           "hashes": [digest], "source": path, "installer": installer, "entries": [],
           "created": datetime.datetime.now().isoformat(timespec="seconds")}
    os.makedirs(LOGS, exist_ok=True)
    log = os.path.join(LOGS, name + ".log")
    busy(_("Preparing %s") % title)
    try:
        rc = run_wait(["new", "--bottle-name", name, "--environment", app["env"]], app, log) \
            if ensure_bottles(log) else 1
    finally:
        idle()
    if rc != 0 or not os.path.isdir(prefix_of(name)):
        tell_crash(name, title, log)
        return 1
    state["apps"][name] = app
    save_state(state)

    if not installer:                          # portable program: entry points at the file
        add_entry_for_exe(name, app, path, title)
        save_state(state)
        return cmd_launch(name, exe=path, state=state)

    before = startmenu_links(prefix_of(name))
    kind = info["installer"]
    app["_run_shares"] = [os.path.dirname(path)]
    if kind == "msi":
        args = ["run", "-b", name, "-e", path, "-a", "/qn"]   # Bottles runs .msi via msiexec /i
    else:
        sargs = silent_args(kind)
        args = ["run", "-b", name, "-e", path] + (["-a", " ".join(sargs)] if sargs else [])
    busy(_("Installing %s") % title)
    try:
        start = time.monotonic()
        rc = run_wait(args, app, log)
        wait_idle(name)
        elapsed = time.monotonic() - start
    finally:
        idle()
        app.pop("_run_shares", None)
    if rc != 0 and elapsed < CRASH_SECONDS:
        tell_crash(name, title, log)
        return 1

    new_links = [p for p in sorted(startmenu_links(prefix_of(name)) - before)
                 if not SKIP_LNK.search(os.path.basename(p))]
    targets = []
    for lnk in new_links:
        exe = windows_to_host(prefix_of(name), lnk_target(lnk))
        if exe and exe.lower().endswith(".exe") and exe not in [t[0] for t in targets]:
            targets.append((exe, os.path.splitext(os.path.basename(lnk))[0]))
    for exe, lnk_title in targets:
        add_entry_for_exe(name, app, exe, lnk_title)
    save_state(state)
    if len(targets) == 1:                      # one program installed: open it right away
        return cmd_launch(name, exe=targets[0][0], state=state)
    return 0


def cmd_launch(name, exe=None, lnk=None, state=None):
    state = state or load_state()
    app = state["apps"].get(name)
    if app is None:
        print(f"unknown app: {name}", file=sys.stderr)
        return 1
    target = exe or lnk
    if target and not target.startswith(prefix_of(name)):
        app["_run_shares"] = [os.path.dirname(target)]
    log = os.path.join(LOGS, name + ".log")
    os.makedirs(LOGS, exist_ok=True)
    start = time.monotonic()
    rc = run_wait(["run", "-b", name, "-e", target], app, log) if target else 1
    app.pop("_run_shares", None)
    if rc != 0 and time.monotonic() - start < CRASH_SECONDS:
        tell_crash(name, app.get("title", name), log)
    return rc


def cmd_list(as_json):
    state = load_state()
    items = []
    for name, app in sorted(state["apps"].items(), key=lambda kv: kv[1].get("title", kv[0]).lower()):
        items.append({"name": name, "title": app.get("title", name), "network": app.get("network", True),
                      "shares": app.get("shares", []), "entries": app.get("entries", []),
                      "created": app.get("created")})
    if as_json:
        print(json.dumps(items))
    else:
        for i in items:
            net = "net" if i["network"] else "offline"
            print(f"{i['title']:<32} {net:<8} {', '.join(i['shares']) or '-'}")
    return 0


def _get(state, name):
    if name not in state["apps"]:
        print(f"unknown app: {name}", file=sys.stderr)
        sys.exit(1)
    return state["apps"][name]


def cmd_set(name, key, value):
    state = load_state()
    app = _get(state, name)
    if key != "network" or value not in ("on", "off"):
        print("usage: set NAME network on|off", file=sys.stderr)
        return 2
    app["network"] = value == "on"
    save_state(state)
    return 0


def cmd_share(name, action, folder):
    state = load_state()
    app = _get(state, name)
    folder = os.path.realpath(os.path.expanduser(folder))
    if folder in ("/", HOME) or not os.path.isdir(folder):
        print("share a specific folder, not / or your whole home", file=sys.stderr)
        return 2
    shares = app.setdefault("shares", [])
    if action == "add" and folder not in shares:
        shares.append(folder)
    elif action == "remove" and folder in shares:
        shares.remove(folder)
    save_state(state)
    return 0


def _drop_bottle(name):
    p = prefix_of(name)
    if os.path.isdir(p) and os.path.realpath(p).startswith(os.path.realpath(BOTTLES_ROOT) + os.sep):
        shutil.rmtree(p)


def cmd_reset(name):
    state = load_state()
    app = _get(state, name)
    remove_entries(app)
    app["programs"] = []
    _drop_bottle(name)
    rc = run_wait(["new", "--bottle-name", name, "--environment", app.get("env", "application")], app,
                  os.path.join(LOGS, name + ".log"))
    save_state(state)
    return rc


def cmd_delete(name):
    state = load_state()
    app = _get(state, name)
    remove_entries(app)
    _drop_bottle(name)
    for f in os.listdir(ICONS) if os.path.isdir(ICONS) else []:
        if f.startswith(name + "-"):
            os.remove(os.path.join(ICONS, f))
    del state["apps"][name]
    save_state(state)
    return 0


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    cmd, rest = argv[0], argv[1:]
    if cmd == "open" and len(rest) == 1:
        return cmd_open(rest[0])
    if cmd == "launch" and rest:
        opts = dict(zip(rest[1::2], rest[2::2]))
        return cmd_launch(rest[0], exe=opts.get("--exe"), lnk=opts.get("--lnk"))
    if cmd == "list":
        return cmd_list("--json" in rest)
    if cmd == "set" and len(rest) == 3:
        return cmd_set(*rest)
    if cmd == "share" and len(rest) == 3 and rest[1] in ("add", "remove"):
        return cmd_share(*rest)
    if cmd == "reset" and len(rest) == 1:
        return cmd_reset(rest[0])
    if cmd == "delete" and len(rest) == 1:
        return cmd_delete(rest[0])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
