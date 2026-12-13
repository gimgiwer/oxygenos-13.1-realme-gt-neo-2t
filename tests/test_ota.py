"""Exercise input validation without a firmware download."""

import hashlib
import io
import json
import tarfile
import tempfile
import unittest
from pathlib import Path

from scripts.prepare_port import REPO, SPEC, child, unpack
from scripts.realme_blocks import BLOCK, restore


class PortInputs(unittest.TestCase):
    def test_reject_unsafe_names(self) -> None:
        for name in ("../escape", "/system", "./app", "a/../b", ""):
            with self.subTest(name=name), self.assertRaises(ValueError):
                child(REPO, name)

    def test_archive_content(self) -> None:
        key = hashlib.sha256(b"abc").hexdigest()
        for name, payload, valid in (
            (key, b"abc", True),
            (key, b"abd", False),
            ("../" + key, b"abc", False),
        ):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as tmp:
                buf = io.BytesIO()
                with tarfile.open(fileobj=buf, mode="w") as archive:
                    info = tarfile.TarInfo(name)
                    info.size = len(payload)
                    archive.addfile(info, io.BytesIO(payload))
                buf.seek(0)
                with tarfile.open(fileobj=buf, mode="r|") as stream:
                    if valid:
                        unpack(stream, Path(tmp), {key})
                        self.assertEqual((Path(tmp) / key).read_bytes(), payload)
                    else:
                        with self.assertRaises(ValueError):
                            unpack(stream, Path(tmp), {key})

    def test_stock_manifest_is_complete(self) -> None:
        plan = json.loads((SPEC / "changes.json").read_text())
        files = {
            line[66:] for line in (SPEC / "stock-files.sha256").read_text().splitlines()
        }
        self.assertEqual(set(plan["stock"].values()), files)
        for key in ("move", "stock", "external", "links", "directories", "remove"):
            for name in plan[key]:
                child(REPO, name)
        for name in plan["external"].values():
            self.assertRegex(name, "^[a-f0-9]{64}$")

    def test_partition_coverage(self) -> None:
        def images(name: str) -> set[str]:
            return {line.split()[1] for line in (SPEC / name).read_text().splitlines()}

        realme = {"vendor.img", "odm.img"}
        self.assertTrue(realme <= images("realme.sha256"))
        self.assertEqual(
            images("oneplus.sha256") | realme, images("../module-fix-partitions.sha256")
        )
        built = {
            line.split()[0] + ".img"
            for line in (SPEC / "erofs.txt").read_text().splitlines()
        }
        self.assertEqual(
            built, images("oneplus.sha256") - {"my_company.img", "my_engineering.img"}
        )

    def test_downloads_are_documented(self) -> None:
        sources = json.loads((SPEC / "sources.json").read_text())
        page = (REPO / "PROVENANCE.md").read_text()
        for brand in ("oneplus", "realme"):
            url = sources[brand] if brand == "realme" else sources[brand][0]
            manifest = SPEC / f"{brand}-zip.sha256"
            checksum, filename = manifest.read_text().split()
            self.assertRegex(checksum, "^[0-9a-f]{64}$")
            self.assertEqual(url.rsplit("/", 1)[1], filename)
            self.assertIn(f"({url})", page)
            self.assertIn(str(manifest.relative_to(REPO)), page)
        self.assertIn(sources["oneplus"][1], page)

    def test_realme_full_ota(self) -> None:
        rows = ["4", "3", "0", "0", "new 4,3,4,0,1", "erase 2,1,2", "zero 2,2,3"]
        payload = b"A" * BLOCK + b"B" * BLOCK
        with tempfile.TemporaryFile() as image:
            restore(rows, 4 * BLOCK, io.BytesIO(payload), image)
            image.seek(0)
            self.assertEqual(
                image.read(), b"B" * BLOCK + bytes(2 * BLOCK) + b"A" * BLOCK
            )

    def test_inconsistent_block_ota(self) -> None:
        for op, length in (
            ("new 2,0,1", BLOCK - 1),
            ("new 2,0,1", BLOCK + 1),
            ("new 4,0,1,0,1", 2 * BLOCK),
            ("new 2,1,2", BLOCK),
            ("move 2,0,1", BLOCK),
            ("new 4,0,1", BLOCK),
        ):
            with (
                self.subTest(op=op),
                tempfile.TemporaryFile() as out,
                self.assertRaises(ValueError),
            ):
                restore(["4", "1", "0", "0", op], BLOCK, io.BytesIO(bytes(length)), out)
