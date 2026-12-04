#!/usr/bin/env python3
"""Lint UI strings for separator chains (rule 25, D19).

UI text never chains facts with a middle dot or bullet ("Wi-Fi · 5 GHz · secure").
Extra information goes into a second line (12 px, Text 2) instead.
Checks string literals in the shell (QML/JS), desktop helpers, package scripts and the
Android app's string resources. Content shown by apps or web pages is out of scope.

Usage: ui-strings.py --check   (exit 1 on findings)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SEPARATORS = ("·", "•", "⋅", "&middot;", "&#183;", "&#xb7;", "\\u00b7", "\\u2022")
GLOBS = ("shell/**/*.qml", "shell/**/*.js", "desktop/**/*.py", "packages/*/bin/*",
         "android-mirror/app/src/main/res/values*/strings.xml",
         "android-mirror/app/src/main/java/**/*.kt")
STRING = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'')


def findings():
    for pattern in GLOBS:
        for path in sorted(ROOT.glob(pattern)):
            if not path.is_file() or "/tests/" in str(path):
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                continue
            xml = path.suffix == ".xml"
            for no, line in enumerate(text.splitlines(), 1):
                parts = [line] if xml else STRING.findall(line)
                if any(sep in part for part in parts for sep in SEPARATORS):
                    yield f"{path.relative_to(ROOT)}:{no}: {line.strip()}"


def main():
    if sys.argv[1:] != ["--check"]:
        sys.exit(__doc__)
    bad = list(findings())
    for b in bad:
        print(b)
    if bad:
        print(f"\n{len(bad)} UI string(s) chain facts with a dot. Put the extra info in a second line (rule 25).")
        sys.exit(1)
    print("ui-strings: no separator chains")


if __name__ == "__main__":
    main()
