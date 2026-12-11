"""Readers for the repository's UTF-8 Apple project and .strings files."""
import json
import re
import subprocess
import sys


def read_project(path):
    # Xcode emits JSON with trailing commas. Match whole strings first so
    # punctuation inside paths or build settings is never rewritten.
    source = re.sub(r'"(?:\\.|[^"\\])*"|,(?=\s*[}\]])',
                    lambda m: "" if m[0] == "," else m[0], path.read_text())
    return json.loads(source)


def read_strings(path):
    if sys.platform == "darwin":
        subprocess.run(["plutil", "-lint", str(path)], check=True, capture_output=True)
    entries = {}
    for line in path.read_text().splitlines():
        if not line.strip() or re.fullmatch(r"/\*.*?\*/", line.strip()):
            continue
        match = re.fullmatch(r'("(?:\\.|[^"\\])*") = ("(?:\\.|[^"\\])*");', line)
        if not match:
            raise ValueError(f"Invalid resource line in {path}: {line}")
        key, value = (json.loads(x) for x in match.groups())
        if key in entries:
            raise ValueError(f"Duplicate key: {key}")
        entries[key] = value
    return entries
