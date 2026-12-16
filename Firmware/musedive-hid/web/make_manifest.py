#!/usr/bin/env python3
# Copyright (c) Meta Platforms, Inc. and affiliates.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Modified for MuseDive HID: one manifest for several chips, and the flash layout checked.

"""Copy the flash images of one ESP-IDF build per chip and write one ESP Web
Tools manifest that lists them all.

Usage: make_manifest.py OUT_DIR NAME BUILD_DIR...

Each build's parts go to OUT_DIR/<chip>/, and OUT_DIR/manifest.json gets one
entry per chip (ESP Web Tools picks the entry whose chipFamily matches the
board it finds).

The manifest's version is the app images' own (their esp_app_desc_t, what the
board answers to ">version"): the page reads the version back after
installing and says Done only if it matches. Every build must have the same.

The images are flashed one by one at their own offsets, exactly like
`idf.py flash`, never as one merged image: only the bootloader, the partition
table and the app are written, each must end before the NVS partition, and
so an update keeps the board's Bluetooth bonds and enrolled phones. Each copy
is named by its content (a SHA-256 prefix before the file name), so a
manifest never names another build's bytes.
"""

import hashlib
import json
import struct
import sys
from pathlib import Path

# ESP-IDF target -> ESP Web Tools chipFamily.
CHIP_FAMILIES = {
    "esp32": "ESP32",
    "esp32s3": "ESP32-S3",
    "esp32c3": "ESP32-C3",
    "esp32c6": "ESP32-C6",
}

# The frozen layout (partitions_hid_4mb.csv). The original ESP32's ROM loads
# the bootloader from 0x1000, every later chip's from 0x0.
BOOTLOADER_OFFSET = {"esp32": 0x1000}
PARTITION_TABLE_OFFSET = 0x8000
APP_OFFSET = 0x10000
# Where the bonds and enrolled phones live. A board updated with a table that moves it starts on an empty NVS
# and loses every pairing.
NVS_OFFSET, NVS_SIZE = 0x200000, 0x10000

PARTITION_MAGIC = 0x50AA   # 0xEBEB is the table's MD5, 0xFFFF the end
DATA_TYPE, NVS_SUBTYPE = 0x01, 0x02


def partitions(table):
    """(type, subtype, offset, size) of each entry of a binary partition table."""
    entries = []
    for i in range(0, len(table) - 31, 32):
        magic, ptype, subtype, offset, size = struct.unpack_from("<HBBII", table, i)
        if magic != PARTITION_MAGIC:
            break
        entries.append((ptype, subtype, offset, size))
    return entries


def partitions_end(table):
    """Where the last partition ends: the flash the build needs."""
    return max((offset + size for _, _, offset, size in partitions(table)), default=0)


def nvs_offset(table):
    """The nvs partition's offset; it must be the frozen layout's."""
    nvs = [(offset, size) for ptype, subtype, offset, size in partitions(table) if (ptype, subtype) == (DATA_TYPE, NVS_SUBTYPE)]
    if len(nvs) != 1:
        raise ValueError("the partition table needs exactly one nvs partition")
    if nvs[0] != (NVS_OFFSET, NVS_SIZE):
        raise ValueError(f"nvs at {nvs[0][0]:#x} ({nvs[0][1]:#x} bytes), not the frozen layout's "
                         f"{NVS_OFFSET:#x} ({NVS_SIZE:#x} bytes)")
    return nvs[0][0]


# esp_app_desc_t follows the image header (24 bytes) and the first segment's
# header (8 bytes): its magic word, then version[32] 16 bytes in.
APP_DESC_OFFSET = 24 + 8
APP_DESC_MAGIC = 0xABCD5432


def app_version(image):
    """The version in an ESP-IDF app image's description."""
    if len(image) < APP_DESC_OFFSET + 48 or image[0] != 0xE9:
        raise ValueError("not an ESP-IDF app image")
    (magic,) = struct.unpack_from("<I", image, APP_DESC_OFFSET)
    if magic != APP_DESC_MAGIC:
        raise ValueError("the app image has no app description")
    raw = image[APP_DESC_OFFSET + 16:APP_DESC_OFFSET + 48]
    version = raw.split(b"\0", 1)[0].decode("ascii")
    if not version:
        raise ValueError("the app image has no version")
    return version


def read_build(build):
    """{chip, version, table, files: {offset: path}} of one build directory."""
    args = json.loads((build / "flasher_args.json").read_text())
    chip = args["extra_esptool_args"]["chip"]
    if chip not in CHIP_FAMILIES:
        raise ValueError(f"{build}: {chip} is not a chip this installer offers")
    files = {int(offset, 16): build / file for offset, file in args["flash_files"].items()}
    expected = {BOOTLOADER_OFFSET.get(chip, 0x0), PARTITION_TABLE_OFFSET, APP_OFFSET}
    if set(files) != expected:
        found = ", ".join(hex(o) for o in sorted(files))
        raise ValueError(f"{build}: flashes at {found}, not the frozen layout's {', '.join(hex(o) for o in sorted(expected))}")
    return {
        "chip": chip,
        "version": app_version((build / args["app"]["file"]).read_bytes()),
        "table": (build / args["partition-table"]["file"]).read_bytes(),
        "files": files,
    }


def write_parts(build, out):
    """Copies a build's parts into `out`, named by content; returns the manifest's parts."""
    nvs = nvs_offset(build["table"])
    parts = []
    for offset, file in sorted(build["files"].items()):
        data = file.read_bytes()
        if offset + len(data) > nvs:
            raise ValueError(f"{file} would reach the nvs partition at {nvs:#x}")
        # Named by content: the installer fetches the parts after the manifest,
        # and a deploy in between leaves this manifest's parts missing (the
        # install stops before writing), never another build's under its names.
        dest = out / build["chip"] / f"{hashlib.sha256(data).hexdigest()[:16]}-{file.name}"
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
        parts.append({"path": dest.relative_to(out).as_posix(), "offset": offset})
    return parts


def make_manifest(out, name, build_dirs):
    builds = [read_build(Path(b)) for b in build_dirs]
    if not builds:
        raise ValueError("no builds given")
    chips = [b["chip"] for b in builds]
    if len(set(chips)) != len(chips):
        raise ValueError(f"more than one build for a chip: {', '.join(chips)}")
    versions = {b["version"] for b in builds}
    if len(versions) != 1:
        raise ValueError(f"the builds have different versions: {', '.join(sorted(versions))}")

    out.mkdir(parents=True, exist_ok=True)
    manifest = {
        "name": name,
        "version": versions.pop(),
        # Offer to erase on first install; updates keep the bonds. Keep it
        # true: false makes ESP Web Tools erase without asking.
        "new_install_prompt_erase": True,
        # The firmware doesn't speak Improv: don't wait for it, so the port
        # is the page's for its version reads.
        "new_install_improv_wait_time": 0,
        # Not ESP Web Tools': the page refuses boards with less flash.
        "min_flash_bytes": max(partitions_end(b["table"]) for b in builds),
        "builds": [{"chipFamily": CHIP_FAMILIES[b["chip"]], "parts": write_parts(b, out)} for b in builds],
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    try:
        make_manifest(Path(sys.argv[1]), sys.argv[2], sys.argv[3:])
    except (ValueError, OSError, KeyError) as e:
        sys.exit(f"make_manifest.py: {e}")


if __name__ == "__main__":
    main()
