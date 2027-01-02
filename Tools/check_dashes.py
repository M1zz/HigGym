#!/usr/bin/env python3
"""깃에 든 글에 엠대시(U+2014) · 엔대시(U+2013)가 있으면 그 자리를 보이고 1 로 끝난다.

번역 표(.xcstrings)의 러시아어만 뺀다. 러시아어에서 엠대시는 "A 는 B 다" 를 잇는 꼭 필요한 문장 부호다.
"""
import json
import subprocess
import sys

DASHES = ("\u2014", "\u2013")
SKIPPED_LANGUAGES = {"ru"}


def has_dash(text):
    return any(dash in text for dash in DASHES)


def found_in(path, text):
    if not path.endswith(".xcstrings"):
        return [f"{path}:{number}" for number, line in enumerate(text.splitlines(), 1) if has_dash(line)]
    found = []
    for key, entry in json.loads(text)["strings"].items():
        languages = entry.pop("localizations", {})
        if has_dash(key) or has_dash(json.dumps(entry, ensure_ascii=False)):
            found.append(f"{path} [열쇠] {key[:60]}")
        for language, value in languages.items():
            if language not in SKIPPED_LANGUAGES and has_dash(json.dumps(value, ensure_ascii=False)):
                found.append(f"{path} [{language}] {key[:60]}")
    return found


files = subprocess.run(["git", "ls-files", "-z"], capture_output=True, text=True, check=True).stdout.split("\0")
problems = []
for path in filter(None, files):
    try:
        with open(path, encoding="utf-8") as file:
            text = file.read()
    except (UnicodeDecodeError, FileNotFoundError, IsADirectoryError):
        continue
    if has_dash(text):
        problems += found_in(path, text)
print("\n".join(problems))
sys.exit(1 if problems else 0)
