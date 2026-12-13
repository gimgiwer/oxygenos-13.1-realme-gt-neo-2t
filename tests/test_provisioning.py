"""Exercise module provisioning without a phone, root or real module payloads."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "partitions/system_ext/bin/ksu_module_installer.sh"
)
EARLY = ".ksu_early_seed_done"
LATE = ".ksu_modules_initial_provisioned"


class Provisioning(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.adb = self.base / "data/adb"
        self.adb.mkdir(parents=True)
        stub = self.base / "ksud"
        stub.write_text('#!/bin/sh\necho "$*" >> /data/calls\n')
        stub.chmod(0o755)
        payload = self.base / "payload"
        payload.mkdir()
        for name in ("Hybrid-Mount", "NeoZygisk", "Vector"):
            (payload / (name + ".zip")).touch()
        self.cmd = [
            "bwrap",
            "--unshare-all",
            "--die-with-parent",
            "--clearenv",
            "--cap-drop",
            "ALL",
            "--ro-bind",
            "/usr",
            "/usr",
            "--symlink",
            "usr/bin",
            "/bin",
            "--symlink",
            "usr/lib",
            "/lib",
            "--symlink",
            "usr/lib64",
            "/lib64",
            "--tmpfs",
            "/tmp",
            "--setenv",
            "TMPDIR",
            "/tmp",
            "--dev",
            "/dev",
            "--proc",
            "/proc",
            "--setenv",
            "PATH",
            "/usr/bin",
            "--bind",
            str(self.base / "data"),
            "/data",
            "--ro-bind",
            str(stub),
            "/system_ext/bin/ksud",
            "--ro-bind",
            str(payload),
            "/system_ext/etc/ksu",
            "--ro-bind",
            str(SCRIPT),
            "/installer",
        ]
        if "OOS_SYSTEM" in os.environ:
            self.cmd.extend(
                [
                    "--ro-bind",
                    os.environ["OOS_SYSTEM"],
                    "/system",
                    "--ro-bind",
                    os.environ["OOS_RUNTIME"],
                    "/apex/com.android.runtime",
                    "/usr/bin/qemu-aarch64-static",
                    "/system/bin/sh",
                ]
            )
        else:
            self.cmd.append("/bin/sh")

    def boot(self, stage="--post-fs-data"):
        subprocess.run([*self.cmd, "/installer", stage], check=True, timeout=15)
        return (self.base / "data/calls").read_text().splitlines()

    def test_removed_modules_stay_absent(self):
        for marker in (EARLY, LATE):
            with self.subTest(marker=marker):
                flag = self.adb / marker
                flag.touch()
                calls = self.boot()
                self.assertFalse((self.adb / "modules").exists())
                self.assertEqual(calls[-1], "post-fs-data")
                flag.unlink()

    def test_disabled_module_is_untouched(self):
        (self.adb / EARLY).touch()
        module = self.adb / "modules/zygisk_vector"
        module.mkdir(parents=True)
        (module / "disable").touch()
        self.boot()
        self.assertEqual([p.name for p in module.iterdir()], ["disable"])

    def test_completed_late_stage_skips_install(self):
        (self.adb / LATE).touch()
        self.assertEqual(self.boot("--boot-completed"), ["feature get su_compat"])

    def test_clean_install_runs_seed_once(self):
        self.assertEqual(self.boot().count("post-fs-data"), 1)
        self.assertTrue((self.adb / EARLY).is_file())
        self.assertTrue((self.adb / "modules/hybrid_mount").is_dir())
        for name in ("config.toml", "module_blacklist.toml"):
            self.assertTrue((self.adb / "hybrid-mount" / name).read_text().strip())
        self.assertEqual(self.boot().count("post-fs-data"), 2)
