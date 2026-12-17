#!/usr/bin/env python3
"""Assemble the installer site from the four chips' builds: the page, one
manifest with every chip's parts, and the licences.

Usage: assemble_site.py SITE_DIR BUILD_DIR... [--source URL --commit SHA]

  ./web/assemble_site.py site build-esp32s3 build-esp32c3 build-esp32c6 build-esp32
  python3 -m http.server 8000 --bind 127.0.0.1 --directory site

Chrome allows Web Serial on http://localhost and http://127.0.0.1. SITE_DIR
is replaced; a folder that is not empty and was not made by this script is
refused. --source and --commit (a public repository URL and a commit) only
add a source link to the page's footer. Nothing here deploys anything.
"""

import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

WEB = Path(__file__).resolve().parent
PROJECT = WEB.parent
REPO = PROJECT.parent.parent
sys.path.insert(0, str(WEB))

from make_manifest import make_manifest  # noqa: E402
from stamp_modules import stamp_site  # noqa: E402

NAME = "MuseDive HID"
MARKER = "build.json"
VENDOR = WEB / "vendor" / "esp-web-tools"
# The page's own licence copies of what ESP Web Tools ships, as .txt so a
# browser shows them instead of downloading them.
VENDOR_LICENCES = {
    "LICENSE": "esp-web-tools-LICENSE.txt",
    "LICENSE-GPL-2.0": "esptool-flasher-stub-GPL-2.0.txt",
    "THIRD_PARTY_LICENSES.md": "esp-web-tools-THIRD_PARTY_LICENSES.txt",
}
# LICENSES/ keeps copies of these repository files; they must not drift.
SAME_AS_REPO = {"Apache-2.0.txt": "LICENSE", "NOTICE.txt": "NOTICE"}


def check_licence_copies():
    for copy, original in SAME_AS_REPO.items():
        repo_file = REPO / original
        if repo_file.is_file() and repo_file.read_bytes() != (PROJECT / "LICENSES" / copy).read_bytes():
            raise ValueError(f"LICENSES/{copy} differs from the repository's {original}; copy it again")


def clear(site):
    if site.exists():
        if any(site.iterdir()) and not (site / MARKER).is_file():
            raise ValueError(f"{site} is not empty and was not made by this script; not replacing it")
        shutil.rmtree(site)
    site.mkdir(parents=True)


def page_files():
    return [WEB / "index.html", *sorted(WEB.glob("*.js"))]


def stamp_for(files):
    """A URL stamp for this page's modules: the given commit, else their content."""
    digest = hashlib.sha256()
    for f in files:
        digest.update(f.name.encode() + b"\0" + f.read_bytes())
    return digest.hexdigest()[:12]


def assemble(site, builds, source=None, commit=None):
    check_licence_copies()
    clear(site)
    for f in page_files():
        shutil.copy2(f, site / f.name)
    for lang in ("en", "ja"):
        for asset in (f"demo-{lang}.mp4", f"poster-{lang}.jpg",
                      *(f"{scene}-{lang}.webp" for scene in ("listen", "ride", "photo", "send", "chat"))):
            shutil.copy2(WEB / asset, site / asset)
    shutil.copytree(VENDOR, site / "vendor" / "esp-web-tools", ignore=shutil.ignore_patterns("README.md", ".gitattributes"))
    manifest = make_manifest(site / "firmware", NAME, builds)

    licences = site / "licenses"
    licences.mkdir()
    for f in sorted((PROJECT / "LICENSES").glob("*.txt")):
        shutil.copy2(f, licences / f.name)
    for name, dest in VENDOR_LICENCES.items():
        shutil.copy2(VENDOR / name, licences / dest)

    stamp_site(site, commit or stamp_for(page_files()))
    (site / MARKER).write_text(json.dumps({"version": manifest["version"], "commit": commit, "source": source}) + "\n")
    return manifest


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("site", type=Path)
    ap.add_argument("builds", nargs="+")
    ap.add_argument("--source", help="https URL of the public repository, for the footer's link")
    ap.add_argument("--commit", help="the commit the builds are from")
    args = ap.parse_args()
    if args.source and not re.fullmatch(r"https://[^\s\"<>]+", args.source):
        ap.error("--source must be an https URL")
    if args.commit and not re.fullmatch(r"[0-9a-f]{7,40}", args.commit):
        ap.error("--commit must be a commit hash")
    try:
        manifest = assemble(args.site, args.builds, args.source, args.commit)
    except (ValueError, OSError, KeyError) as e:
        sys.exit(f"assemble_site.py: {e}")
    chips = ", ".join(b["chipFamily"] for b in manifest["builds"])
    print(f"assembled {args.site}: MuseDive HID {manifest['version']} for {chips}")


if __name__ == "__main__":
    main()
