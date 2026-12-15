#!/usr/bin/env python3
"""Check the Git index or release assets locally. Never echo matched values."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import zipfile


LOCAL_FILE = re.compile(
    r"(^|/)(?:\.env(?!\.example$)(?:\.[^/]*)?|\.DS_Store|folder-access\.json|"
    r"xcuserdata|\.venv|DerivedData|\.build|[^/]+\.(?:xcuserstate|xcarchive|xcresult|"
    r"local\.xcconfig|dSYM|trace|log|ips|crash|p8|p12|pfx|pem|key|cer|keychain(?:-db)?|"
    r"mobileprovision|provisionprofile|dmg|zip))(?:/|$)", re.I)
LOCAL_PATH = re.compile(
    rb"/(?:Users/(?!Shared(?:/|\b))|home/)[^/\s]+|/var/folders/[a-z0-9_]{2}/", re.I)
EMAIL = re.compile(rb"[\w.%+-]{1,64}@([\w.-]{1,180}\.[a-zA-Z]{2,24})\b")
NOREPLY = b"users.noreply.github.com"
EXAMPLES = {b"example.com", b"example.org", b"example.net", NOREPLY}
PNG = b"\x89PNG\r\n\x1a\n"


def image_metadata(data):
    """Walk chunk boundaries, not arbitrary compressed pixels."""
    if data.startswith(PNG):
        offset, order, header = 8, "big", 12
    elif data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        offset, order, header = 12, "little", 8
    elif data.startswith(b"\xff\xd8"):
        # APP1 contains EXIF/XMP; APP13 and COM can contain IPTC and comments.
        offset = 2
        while offset < len(data):
            if data[offset] != 255:
                return True
            offset += 1
            if offset == len(data):
                return True
            marker = data[offset]
            if marker == 255:
                continue
            if marker in (0xDA, 0xD9):
                return False
            if marker in (0xE1, 0xED, 0xFE):
                return True
            size = int.from_bytes(data[offset+1:offset+3], "big")
            if size < 2:
                return True
            offset += 1 + size
        return True
    else:
        return False

    while offset < len(data):
        if offset + header > len(data):
            return True
        first, second = data[offset:offset+4], data[offset+4:offset+8]
        size, kind = (first, second) if order == "big" else (second, first)
        if kind in (b"eXIf", b"iTXt", b"tEXt", b"zTXt", b"EXIF", b"XMP "):
            return True
        length = int.from_bytes(size, order)
        offset += header + length + (length % 2 if order == "little" else 0)
    return offset != len(data)


def content_issue(data, binary=False):
    if LOCAL_PATH.search(data):
        return "local user or temporary path"
    if b"-----BEGIN " in data and re.search(rb"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----", data):
        return "private signing material"
    if b"@" in data:
        for match in EMAIL.finditer(data):
            # Very short byte sequences in compressed artwork can resemble mail.
            if binary and len(match[0]) < 8:
                continue
            if match[1].lower() not in EXAMPLES:
                return "non-example email address"
    return None


def check(name, data):
    if content_issue(os.fsencode(name)):
        raise SystemExit("Privacy check: personal information in a filename (redacted).")
    if LOCAL_FILE.search(name):
        raise SystemExit("Privacy check: local-only file " + ascii(name))
    if image_metadata(data):
        raise SystemExit(f"Privacy check: remove image metadata or repair {ascii(name)}.")

    binary = b"\0" in data
    issue = content_issue(data, binary)
    if binary and not issue:
        # Read UTF-16 runs separately; joining unrelated C strings invents emails.
        for run in re.finditer(rb"(?:[\x20-\x7e]\0){6,}", data):
            issue = content_issue(run[0][::2])
            if issue:
                break
    if issue:
        raise SystemExit(f"Privacy check: {issue} in {ascii(name)}. Remove it before sharing.")


def git(*args, **kwargs):
    return subprocess.check_output(["git", *args], **kwargs)


def check_index(staged=False):
    changed = None
    if staged:
        changed = set(git("diff", "--cached", "--no-renames", "--name-only",
                          "--diff-filter=ACMT", "-z").split(b"\0"))
    # Read the exact blobs about to be committed, even with partial staging.
    paths = []
    objects = []
    for entry in git("ls-files", "--stage", "-z").split(b"\0"):
        if not entry:
            continue
        meta, name = entry.split(b"\t", 1)
        if changed is not None and name not in changed:
            continue
        mode, oid, stage = meta.split()
        if stage != b"0" or mode == b"160000":
            raise SystemExit("Privacy check requires a resolved index without submodules.")
        paths.append(os.fsdecode(name))
        objects.append(oid + b"\n")
    with subprocess.Popen(["git", "cat-file", "--batch"], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE) as process:
        try:
            for name, oid in zip(paths, objects):
                process.stdin.write(oid)
                process.stdin.flush()
                header = process.stdout.readline().split()
                if len(header) != 3 or header[1] != b"blob":
                    raise SystemExit("Privacy check could not read a staged object.")
                data = process.stdout.read(int(header[2]))
                if process.stdout.read(1) != b"\n":
                    raise SystemExit("Privacy check encountered an incomplete object.")
                check(name, data)
        finally:
            process.stdin.close()
    if process.returncode:
        raise SystemExit("Privacy check could not finish reading Git objects.")
    print(f"Privacy check passed: {len(paths)} indexed files.")


def check_identity():
    for field in ("GIT_AUTHOR_IDENT", "GIT_COMMITTER_IDENT"):
        identity = git("var", field)
        if not re.search(rb"<[^<>\s@]+@" + re.escape(NOREPLY) + rb"> ", identity, re.I):
            raise SystemExit("Privacy check: use your GitHub noreply email for author and committer.")


def check_zip(path):
    with zipfile.ZipFile(path) as archive:
        check("ZIP comment", archive.comment)
        for entry in archive.infolist():
            check(entry.filename, archive.read(entry))
            if entry.comment:
                check("ZIP entry comment", entry.comment)


def check_disk(mount):
    for path in mount.rglob("*"):
        name = path.relative_to(mount).as_posix()
        if path.is_symlink():
            data = os.fsencode(os.readlink(path))
        elif path.is_file():
            data = path.read_bytes()
        else:
            data = b""
        check(name, data)


def install_hooks():
    # Git's named hooks coexist with core.hooksPath, including commit policies.
    for event, flag in (("pre-commit", "--staged"), ("commit-msg", "--message")):
        name = "filetile-privacy-" + event
        key = "hook." + name
        command = "python3 scripts/check_privacy.py " + flag
        active = subprocess.run(
            ["git", "-c", key + ".event=" + event, "-c", key + ".command=" + command,
             "hook", "list", event], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if active.returncode or name.encode() not in active.stdout.splitlines():
            raise SystemExit("A Git version with named hooks is required. Run --staged manually.")
        git("config", "--local", key + ".command", command)
        git("config", "--local", key + ".event", event)
    print("Enabled Filetile privacy checks in this clone.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    options = parser.add_mutually_exclusive_group()
    options.add_argument("--install", action="store_true", help="Enable Git hooks for this clone")
    options.add_argument("--staged", action="store_true", help="Check staged changes and Git identities")
    options.add_argument("--message", type=Path, help="Check a Git commit message")
    args = parser.parse_args()
    if args.install:
        install_hooks()
    elif args.message:
        check("commit message", git("stripspace", "--strip-comments", input=args.message.read_bytes()))
    else:
        if args.staged:
            check_identity()
        check_index(args.staged)


if __name__ == "__main__":
    main()
