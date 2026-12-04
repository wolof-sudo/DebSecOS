"""Offline tests for debsecos-winapps: naming, installer detection, .lnk parsing,
and the open/launch flow against a fake bottles-cli (no Flatpak, no Wine)."""
import json
import os
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.join(HERE, "..", "debsecos_winapps.py")
sys.path.insert(0, os.path.dirname(MOD))
import debsecos_winapps as w  # noqa: E402


def make_lnk(target):
    """Minimal MS-SHLLINK with LinkInfo + LocalBasePath (ANSI)."""
    header = bytearray(0x4C)
    struct.pack_into("<I", header, 0, 0x4C)
    struct.pack_into("<I", header, 0x14, 0x02)           # HasLinkInfo
    path = target.encode("cp1252") + b"\x00"
    info_header = 0x1C
    volume = struct.pack("<IIII", 0x11, 3, 0, 0x10) + b"\x00"
    vol_off = info_header
    base_off = vol_off + len(volume)
    body = volume + path + b"\x00"
    info = struct.pack("<IIIIIII", info_header + len(body), info_header, 1, vol_off, base_off, 0, base_off + len(path))
    return bytes(header) + info + body


def check(cond, msg):
    if not cond:
        raise SystemExit("FAIL: " + msg)
    print("ok  ", msg)


def main():
    check(w.display_name("/x/Firefox Setup 128.0.exe") == "Firefox", "name strips setup + version")
    check(w.display_name("/x/notepad++_8.6_x64_installer.exe") == "notepad++", "name strips arch + installer")
    check(w.display_name("/x/setup.exe") == "Windows app", "bare setup.exe gets a neutral name")
    check(w.display_name("/x/a.exe", "Paint.NET") == "Paint.NET", "product name wins")
    check(w.bottle_name("Paint.NET", "abcdef123") == "Paint-NET-abcdef", "bottle name is slug + hash")
    check(w.looks_like_installer("/x/tool.exe", None) is False, "plain exe is a program")
    check(w.looks_like_installer("/x/ToolInstall.exe", None), "install in name is an installer")
    check(w.silent_args("nsis") == ["/S"] and w.silent_args(None) is None, "silent switches")
    check(w._desktop_quote("/home/a b/x%.exe") == '"/home/a b/x%%.exe"', "desktop Exec quoting")

    with tempfile.TemporaryDirectory() as tmp:
        # installer kind from file content
        nsis = os.path.join(tmp, "x.exe")
        with open(nsis, "wb") as f:
            f.write(b"MZ" + b"\0" * 100 + b"Nullsoft Install System")
        check(w.pe_info(nsis)["installer"] == "nsis", "NSIS detected from content")

        # .lnk → host path, case-insensitive
        prefix = os.path.join(tmp, "bottle")
        exe_dir = os.path.join(prefix, "drive_c/Program Files/Demo")
        os.makedirs(exe_dir)
        open(os.path.join(exe_dir, "Demo.exe"), "wb").close()
        lnk_dir = os.path.join(prefix, "drive_c/ProgramData/Microsoft/Windows/Start Menu/Programs/Demo")
        os.makedirs(lnk_dir)
        lnk = os.path.join(lnk_dir, "Demo.lnk")
        with open(lnk, "wb") as f:
            f.write(make_lnk(r"C:\PROGRAM FILES\demo\demo.exe"))
        open(os.path.join(lnk_dir, "Uninstall Demo.lnk"), "wb").close()
        check(w.lnk_target(lnk) == r"C:\PROGRAM FILES\demo\demo.exe", "lnk target parsed")
        check(w.windows_to_host(prefix, w.lnk_target(lnk)) == os.path.join(exe_dir, "Demo.exe"), "lnk maps into prefix")
        check(len(w.startmenu_links(prefix)) == 2, "start menu scan")

        # full flow with a fake bottles-cli
        env = dict(os.environ, XDG_DATA_HOME=os.path.join(tmp, "share"),
                   DEBSECOS_BOTTLES_ROOT=os.path.join(tmp, "bottles"), DEBSECOS_WINAPPS_ANSWER="open")
        fake = os.path.join(tmp, "fake-bottles-cli")
        with open(fake, "w") as f:
            f.write(f"""#!/usr/bin/env python3
import os, sys, shutil
root = os.environ["DEBSECOS_BOTTLES_ROOT"]
a = sys.argv[1:]
open(os.path.join(root, "calls.log"), "a").write(" ".join(a) + "\\n")
if a[0] == "new":
    os.makedirs(os.path.join(root, a[2], "drive_c/users/me"), exist_ok=True)
elif a[0] == "run" and "setup" in a[4].lower():
    p = os.path.join(root, a[2])
    shutil.copytree({prefix!r} + "/drive_c/Program Files", p + "/drive_c/Program Files")
    shutil.copytree({prefix!r} + "/drive_c/ProgramData", p + "/drive_c/ProgramData")
elif a[0] == "run" and "crash" in a[4]:
    sys.exit(3)
""")
        os.chmod(fake, 0o755)
        env["DEBSECOS_BOTTLES_CLI"] = fake
        os.makedirs(env["DEBSECOS_BOTTLES_ROOT"])
        setup = os.path.join(tmp, "Demo-Setup-1.2.exe")
        with open(setup, "wb") as f:
            f.write(b"MZ Nullsoft")
        r = subprocess.run([sys.executable, "-I", MOD, "open", setup], env=env, capture_output=True, text=True)
        check(r.returncode == 0, "open installer exits 0 " + r.stderr)
        calls = open(os.path.join(env["DEBSECOS_BOTTLES_ROOT"], "calls.log")).read().splitlines()
        check(calls[0].startswith("new --bottle-name Demo-") and "--environment application" in calls[0], "bottle created")
        check(calls[1].endswith("-a /S"), "NSIS installer runs silent")
        check(calls[2].startswith("run -b Demo-") and calls[2].endswith("Demo.exe"), "installed app opened right away")
        apps = os.path.join(env["XDG_DATA_HOME"], "applications")
        entries = os.listdir(apps)
        check(len(entries) == 1, "one launcher entry, uninstaller skipped")
        text = open(os.path.join(apps, entries[0])).read()
        check("Name=Demo\n" in text and "StartupWMClass=demo.exe" in text and "X-DebSecOS-Windows" in text, "entry content")
        state = json.load(open(os.path.join(env["XDG_DATA_HOME"], "debsecos/winapps/state.json")))
        name = next(iter(state["apps"]))
        # second open of the same file: no question, no new bottle
        env2 = dict(env, DEBSECOS_WINAPPS_ANSWER="cancel")
        subprocess.run([sys.executable, "-I", MOD, "open", setup], env=env2, check=True)
        calls = open(os.path.join(env["DEBSECOS_BOTTLES_ROOT"], "calls.log")).read().splitlines()
        check(len(calls) == 4 and calls[3].startswith("run -b " + name) and calls[3].endswith("Demo.exe"), "known installer opens the installed app, no question")
        # settings
        subprocess.run([sys.executable, "-I", MOD, "set", name, "network", "off"], env=env, check=True)
        out = subprocess.run([sys.executable, "-I", MOD, "list", "--json"], env=env, capture_output=True, text=True).stdout
        check(json.loads(out)[0]["network"] is False, "network toggle stored")
        r = subprocess.run([sys.executable, "-I", MOD, "share", name, "add", tmp + "/.."], env=env)
        check(r.returncode == 0, "share a folder")
        r = subprocess.run([sys.executable, "-I", MOD, "share", name, "add", os.path.expanduser("~")], env=env)
        check(r.returncode == 2, "whole home refused")
        # cancelled first open does nothing
        other = os.path.join(tmp, "tool.exe")
        open(other, "wb").write(b"MZ other")
        subprocess.run([sys.executable, "-I", MOD, "open", other], env=env2, check=True)
        check(len(open(os.path.join(env["DEBSECOS_BOTTLES_ROOT"], "calls.log")).read().splitlines()) == 4, "cancel creates nothing")
        # delete
        subprocess.run([sys.executable, "-I", MOD, "delete", name], env=env, check=True)
        check(os.listdir(apps) == [] and not os.path.exists(os.path.join(env["DEBSECOS_BOTTLES_ROOT"], name)), "delete cleans up")
    print("all winapps tests passed")


if __name__ == "__main__":
    main()
