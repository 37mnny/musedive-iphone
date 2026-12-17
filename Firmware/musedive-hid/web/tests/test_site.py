"""The manifest (make_manifest.py) and the assembled site (assemble_site.py),
from stand-in ESP-IDF build folders: python3 -m unittest discover -s web/tests"""

import json
import re
import struct
import sys
import tempfile
import unittest
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(WEB))

import assemble_site  # noqa: E402
from make_manifest import make_manifest  # noqa: E402

CHIPS = ["esp32s3", "esp32c3", "esp32c6", "esp32"]
HID_TABLE = [(0x00, 0x00, 0x10000, 0x1F0000), (0x01, 0x02, 0x200000, 0x10000)]   # partitions_hid_4mb.csv
IDF_DEFAULT_TABLE = [(0x01, 0x02, 0x9000, 0x6000), (0x00, 0x00, 0x10000, 0x100000)]


def partition_table(entries):
    rows = b"".join(struct.pack("<HBBII16sI", 0x50AA, t, s, o, n, b"x", 0) for t, s, o, n in entries)
    rows += struct.pack("<H", 0xEBEB) + b"\0" * 30
    return rows + b"\xff" * (0xC00 - len(rows))


def app_image(version, size=0x2000):
    head = bytes([0xE9, 1]) + b"\0" * 22 + b"\0" * 8
    desc = struct.pack("<I", 0xABCD5432) + b"\0" * 12 + version.encode().ljust(32, b"\0")
    return (head + desc).ljust(size, b"\xaa")


def fake_build(root, chip, version="0.1.0", table=HID_TABLE, extra=None):
    build = root / f"build-{chip}"
    (build / "bootloader").mkdir(parents=True)
    (build / "partition_table").mkdir()
    (build / "bootloader" / "bootloader.bin").write_bytes(chip.encode() * 100)
    (build / "partition_table" / "partition-table.bin").write_bytes(partition_table(table))
    (build / "musedive-hid.bin").write_bytes(app_image(version))
    boot = "0x1000" if chip == "esp32" else "0x0"
    files = {boot: "bootloader/bootloader.bin", "0x8000": "partition_table/partition-table.bin", "0x10000": "musedive-hid.bin"}
    files.update(extra or {})
    (build / "flasher_args.json").write_text(json.dumps({
        "flash_files": files,
        "partition-table": {"offset": "0x8000", "file": "partition_table/partition-table.bin"},
        "app": {"offset": "0x10000", "file": "musedive-hid.bin"},
        "extra_esptool_args": {"chip": chip},
    }))
    return build


class Manifest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_one_manifest_lists_every_chip_with_its_parts_at_the_frozen_offsets(self):
        builds = [fake_build(self.root, c) for c in CHIPS]
        out = self.root / "firmware"
        manifest = make_manifest(out, "MuseDive HID", builds)
        self.assertEqual(json.loads((out / "manifest.json").read_text()), manifest)
        self.assertEqual(manifest["version"], "0.1.0")
        self.assertIs(manifest["new_install_prompt_erase"], True)
        self.assertEqual(manifest["new_install_improv_wait_time"], 0)
        self.assertEqual(manifest["min_flash_bytes"], 0x210000)
        families = [b["chipFamily"] for b in manifest["builds"]]
        self.assertEqual(families, ["ESP32-S3", "ESP32-C3", "ESP32-C6", "ESP32"])
        for chip, entry in zip(CHIPS, manifest["builds"]):
            offsets = [p["offset"] for p in entry["parts"]]
            self.assertEqual(offsets, [0x1000 if chip == "esp32" else 0x0, 0x8000, 0x10000], chip)
            for part, name in zip(entry["parts"], ["bootloader.bin", "partition-table.bin", "musedive-hid.bin"]):
                self.assertRegex(part["path"], rf"^{chip}/[0-9a-f]{{16}}-{re.escape(name)}$")
                self.assertTrue((out / part["path"]).is_file())

    def test_parts_are_named_by_content(self):
        manifest = make_manifest(self.root / "a", "x", [fake_build(self.root, "esp32c3")])
        other = self.root / "other"
        other.mkdir()
        changed = make_manifest(self.root / "b", "x", [fake_build(other, "esp32c3", version="0.1.1")])
        self.assertEqual(manifest["builds"][0]["parts"][0]["path"], changed["builds"][0]["parts"][0]["path"])
        self.assertNotEqual(manifest["builds"][0]["parts"][2]["path"], changed["builds"][0]["parts"][2]["path"])

    def test_nvs_anywhere_but_the_frozen_place_is_refused(self):
        build = fake_build(self.root, "esp32s3", table=IDF_DEFAULT_TABLE)
        with self.assertRaisesRegex(ValueError, "nvs at 0x9000 .* not the frozen layout's 0x200000"):
            make_manifest(self.root / "out", "x", [build])
        other = self.root / "other"
        other.mkdir()
        moved = [(0x00, 0x00, 0x10000, 0x2F0000), (0x01, 0x02, 0x300000, 0x10000)]
        with self.assertRaisesRegex(ValueError, "nvs at 0x300000"):
            make_manifest(self.root / "out", "x", [fake_build(other, "esp32s3", table=moved)])
        smaller = self.root / "smaller"
        smaller.mkdir()
        resized = [(0x00, 0x00, 0x10000, 0x1F0000), (0x01, 0x02, 0x200000, 0x6000)]
        with self.assertRaisesRegex(ValueError, r"\(0x6000 bytes\)"):
            make_manifest(self.root / "out", "x", [fake_build(smaller, "esp32s3", table=resized)])

    def test_a_part_that_would_reach_nvs_is_refused(self):
        build = fake_build(self.root, "esp32s3")
        (build / "musedive-hid.bin").write_bytes(app_image("0.1.0", size=0x1F0001))
        with self.assertRaisesRegex(ValueError, "would reach the nvs partition at 0x200000"):
            make_manifest(self.root / "out", "x", [build])

    def test_anything_but_bootloader_table_and_app_is_refused(self):
        build = fake_build(self.root, "esp32s3", extra={"0xd000": "musedive-hid.bin"})
        with self.assertRaisesRegex(ValueError, "not the frozen layout"):
            make_manifest(self.root / "out", "x", [build])

    def test_builds_of_different_versions_or_the_same_chip_are_refused(self):
        a = fake_build(self.root, "esp32s3")
        b = fake_build(self.root, "esp32c3", version="0.2.0")
        with self.assertRaisesRegex(ValueError, "different versions"):
            make_manifest(self.root / "out", "x", [a, b])
        other = self.root / "other"
        other.mkdir()
        with self.assertRaisesRegex(ValueError, "more than one build"):
            make_manifest(self.root / "out", "x", [a, fake_build(other, "esp32s3")])


class Site(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.builds = [fake_build(self.root, c) for c in CHIPS]
        self.site = self.root / "site"

    def tearDown(self):
        self.tmp.cleanup()

    def test_the_site_has_the_page_the_firmware_and_every_licence_it_links(self):
        assemble_site.assemble(self.site, self.builds, "https://example.invalid/repo", "0123456789abcdef")
        page = (self.site / "index.html").read_text()
        self.assertTrue((self.site / "firmware" / "manifest.json").is_file())
        for lang in ("en", "ja"):
            for asset in (f"demo-{lang}.mp4", f"poster-{lang}.jpg",
                      *(f"{scene}-{lang}.webp" for scene in ("listen", "ride", "photo", "send", "chat"))):
                self.assertEqual((self.site / asset).stat().st_size, (WEB / asset).stat().st_size)
        links = re.findall(r'href="(licenses/[^"]+)"', page)
        self.assertGreaterEqual(len(links), 14)
        for link in links:
            self.assertTrue((self.site / link).is_file(), link)
        shipped = sorted(p.name for p in (WEB.parent / "LICENSES").glob("*.txt"))
        self.assertEqual(sorted(link.split("/")[1] for link in links if link.split("/")[1] in shipped), shipped)
        self.assertEqual(json.loads((self.site / "build.json").read_text()),
                         {"version": "0.1.0", "commit": "0123456789abcdef", "source": "https://example.invalid/repo"})

    def test_the_page_loads_this_assembly_s_modules_only(self):
        assemble_site.assemble(self.site, self.builds)
        page = (self.site / "index.html").read_text()
        stamp = re.search(r'src="page\.js\?v=([0-9a-f]{12})"', page)[1]
        # The button's module URL changes with the page; the dialog it imports keeps the URL page.js loads it by.
        self.assertIn(f'src="vendor/esp-web-tools/install-button.js?v={stamp}"', page)
        for module in self.site.glob("*.js"):
            for spec in re.findall(r"""(?:\bfrom|\bimport)\s*\(?\s*["'](\.[^"']+)["']""", module.read_text()):
                if "/vendor/" in spec:
                    self.assertTrue((self.site / spec.split("?")[0]).is_file(), spec)
                else:
                    self.assertTrue(spec.endswith(f"?v={stamp}"), f"{module.name}: {spec}")
                    self.assertTrue((self.site / spec.split("?")[0]).is_file(), spec)
        self.assertFalse((self.site / "vendor" / "esp-web-tools" / "README.md").exists())

    def test_a_folder_it_did_not_make_is_never_replaced(self):
        self.site.mkdir()
        (self.site / "notes.txt").write_text("mine")
        with self.assertRaisesRegex(ValueError, "not made by this script"):
            assemble_site.assemble(self.site, self.builds)
        self.assertEqual((self.site / "notes.txt").read_text(), "mine")
        (self.site / "notes.txt").unlink()
        assemble_site.assemble(self.site, self.builds)
        assemble_site.assemble(self.site, self.builds)

    def test_the_licence_copies_match_the_repository(self):
        assemble_site.check_licence_copies()


if __name__ == "__main__":
    unittest.main()
