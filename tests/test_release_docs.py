"""Check bilingual release links without publishing anything."""

import base64
import io
import json
import re
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from scripts.release_docs import URL, main, render


class ReleaseDocs(unittest.TestCase):
    def setUp(self):
        self.readme = Path("README.md").read_text()
        self.guide = Path("BUILD.md").read_text()

    def test_current_links_agree(self):
        tag = re.search(re.escape(URL) + r"(v[^)]+)", self.readme)
        assert tag
        digest = re.search(r"echo '([a-f0-9]{64})  super.img'", self.guide)
        assert digest
        self.assertEqual(
            render(tag[1], digest[1], self.readme, self.guide),
            {"README.md": self.readme, "BUILD.md": self.guide},
        )

    def test_reject_non_firmware_and_incomplete_docs(self):
        with self.assertRaises(ValueError):
            render("port-inputs", "a" * 64, self.readme, self.guide)
        with self.assertRaises(ValueError):
            render(
                "v2027.01.02-beta.3",
                "a" * 64,
                self.readme.replace("Скачать", ""),
                self.guide,
            )

    def test_update_both_languages_and_hashes(self):
        docs = render("v2027.01.02-alpha.3", "b" * 64, self.readme, self.guide)
        self.assertEqual(docs["BUILD.md"].count("b" * 64 + "  super.img"), 2)
        self.assertEqual(
            docs["README.md"].count("/tag/port-inputs"),
            self.readme.count("/tag/port-inputs"),
        )
        self.assertIn("Download Alpha 3]", docs["README.md"])

    def test_commit_is_limited_to_two_files_at_tagged_head(self):
        tag = "v2027.01.02-rc.1"
        out = io.StringIO()
        with (
            patch.dict(
                "os.environ",
                TAG=tag,
                GITHUB_REPOSITORY="test/repo",
                GITHUB_SHA="a" * 40,
            ),
            redirect_stdout(out),
        ):
            main()
        change = json.loads(out.getvalue())["variables"]["input"]
        self.assertEqual(change["expectedHeadOid"], "a" * 40)
        self.assertEqual(change["branch"]["branchName"], "main")
        docs = {
            entry["path"]: base64.b64decode(entry["contents"]).decode()
            for entry in change["fileChanges"]["additions"]
        }
        self.assertEqual(set(docs), {"README.md", "BUILD.md"})
        for text in docs.values():
            self.assertEqual(text.count(f"RC 1]({URL}{tag})"), 2)
        self.assertEqual(docs["BUILD.md"].count("2027.01.02-rc.1-super.img.part"), 2)
