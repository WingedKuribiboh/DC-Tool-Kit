#!/usr/bin/env python3
"""
Update-Self  --  module 3 of the toolkit update utility: updates the toolkit itself.

Compares system\\Update\\VERSION with the latest GitHub release. When the release is newer, downloads
this OS's installer into the computer's temp folder (not the drive: the installer replaces system\\),
verifies its sha256 and reports it with "@@INSTALL|path". This script never installs by itself: the
caller starts the installer once the updater has let go of the drive's files.

    python update_self.py --list     check only, download nothing
    python update_self.py            download the newer installer
    python update_self.py --force    download the latest release even if not newer
    --result FILE                    also write the installer path to FILE (UpdateToolkit.command)

Exit code: 0 ok, 1 failed.
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # -I mode does not add the script dir
import updlib
from updlib import *                                             # noqa: F401,F403

REPO = "WingedKuribiboh/DC-Tool-Kit"
VERSION_FILE = os.path.join(SCRIPT_DIR, "VERSION")


def parse_version(s):
    """'v1.2.1' -> (1, 2, 1); None if it is not a version number."""
    m = re.fullmatch(r"v?(\d+(?:\.\d+)*)", (s or "").strip())
    if not m:
        return None
    parts = [int(p) for p in m.group(1).split(".")]
    return tuple(parts + [0] * (4 - len(parts)))


def installed_version():
    try:
        with open(VERSION_FILE, "r", encoding="utf-8-sig") as f:
            return f.read().strip()
    except OSError:
        return ""


def pick_asset(release, platform):
    suffix = {"win32": "-windows.exe", "darwin": "-mac.zip"}.get(platform)
    if not suffix:
        raise UpdateError("the toolkit installer only runs on Windows and macOS")
    for a in release.get("assets", []):
        if a["name"].startswith("DC-Tool-Kit-") and a["name"].endswith(suffix) \
                and os.path.basename(a["name"]) == a["name"]:
            return a
    raise UpdateError("release %s has no *%s installer" % (release.get("tag_name"), suffix))


def fetch(asset, tag):
    """Download and verify the installer into the temp folder; return its path."""
    digest = asset.get("digest") or ""
    if not digest.startswith("sha256:"):
        raise UpdateError("GitHub lists no sha256 for %s; install it by hand" % asset["name"])
    work = tempfile.mkdtemp(prefix="dctoolkit-%s-" % re.sub(r"[^\w.]", "_", tag))
    path = os.path.join(work, asset["name"])
    download(asset["browser_download_url"], path, asset.get("size"))
    if sha256_file(path, "verifying sha256") != digest[7:].lower():
        os.remove(path)
        raise UpdateError("checksum mismatch; download discarded")
    print("               sha256 OK")
    return path


def unpack_mac(path):
    """Unzip the Mac package; return the installer shell script inside it."""
    out = os.path.join(os.path.dirname(path), "unpacked")
    r = subprocess.run(["/usr/bin/ditto", "-x", "-k", path, out])   # keeps permissions and signature
    if r.returncode != 0:
        raise UpdateError("could not unzip " + os.path.basename(path))
    app = os.path.join(out, "DC Tool Kit Installer.app", "Contents", "Resources", "main.sh")
    if os.path.isfile(app):
        return app
    for n in os.listdir(out):                  # packages built on Windows hold a bare .command
        if n.endswith("-mac.command"):
            return os.path.join(out, n)
    raise UpdateError("no installer found in " + os.path.basename(path))


def check(root, force, dry, result=None):
    have = installed_version()
    release = http_json("https://api.github.com/repos/%s/releases/latest" % REPO)
    tag = release["tag_name"]
    latest = parse_version(tag)
    print("[%-12s] %-20s installed: %s | latest: %s" % ("toolkit", "DC Tool Kit", have or "unknown", tag))
    if latest is None:
        raise UpdateError("latest release tag %r is not a version number" % tag)
    current = parse_version(have)
    if current is not None and current >= latest and not force:
        print("               up to date")
        return
    asset = pick_asset(release, sys.platform)
    if dry:
        print("               would download %s" % asset["name"])
        return
    if os.path.exists(os.path.join(root, ".git")):
        raise UpdateError("%s is a git checkout; update it with git pull" % root)
    if os.path.exists(os.path.join(root, SYSTEM_DIR, "key.txt")):
        raise UpdateError("system/key.txt holds a BitLocker key and the installer would delete it; "
                          "finish the unlock or remove the file, then try again")
    path = fetch(asset, tag)
    if sys.platform == "darwin":
        path = unpack_mac(path)
    print("               ready to install %s" % tag)
    updlib.emit("INSTALL", path)
    if result:
        with open(result, "w", encoding="utf-8") as f:
            f.write(path)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Update the toolkit itself from the latest GitHub release.")
    ap.add_argument("--root", default=DEFAULT_ROOT, help="toolkit drive root (default: %(default)s)")
    ap.add_argument("--list", "--dry-run", "-n", dest="dry", action="store_true",
                    help="only report status; download nothing")
    ap.add_argument("--force", "-f", action="store_true", help="reinstall even if up to date")
    ap.add_argument("--machine", action="store_true", help=argparse.SUPPRESS)
    ap.add_argument("--result", help=argparse.SUPPRESS)
    args = ap.parse_args(argv)
    updlib.MACHINE = args.machine
    updlib.emit("ENTRY", 1, 1, "toolkit", "DC Tool Kit")
    try:
        check(args.root, args.force, args.dry, args.result)
    except Exception as e:
        print("               FAILED: %s" % e)
        updlib.emit("DONE", 0, 1)
        return 1
    updlib.emit("DONE", 1, 0)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\nInterrupted.")
        sys.exit(130)
