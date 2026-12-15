# SPDX-License-Identifier: GPL-3.0-or-later
import io
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

from diagnostics import boot_mode


class BootModeTest(unittest.TestCase):
    def test_both_fastboot_modes_and_malformed_reply(self):
        for response, expected in (
            ("is-userspace: yes\nFinished.", "fastbootd (Android userspace)"),
            ("(bootloader) is-userspace: no", "fastboot (bootloader)"),
            (
                "is-userspace: yes\nis-userspace: no",
                "fastboot visible; userspace mode not confirmed",
            ),
            ("FAIL (USB stalled)", "fastboot visible; userspace mode not confirmed"),
        ):
            with self.subTest(response=response):
                commands = {
                    ("adb", "devices"): "List of devices attached\n",
                    ("fastboot", "devices"): "private-serial\tfastboot\n",
                    (
                        "fastboot",
                        "-s",
                        "private-serial",
                        "getvar",
                        "is-userspace",
                    ): response,
                }
                self.assertEqual(
                    boot_mode.snapshot(lambda *args, table=commands: table[args]),
                    expected,
                )

    def test_usb_transition_ignores_wifi_and_emulators(self):
        commands = {
            ("adb", "devices"): (
                "192.0.2.50:5555 device\nphone._adb-tls-connect._tcp device\n"
                "emulator-5554 device"
            ),
            ("fastboot", "devices"): "attached fastboot",
            (
                "fastboot",
                "-s",
                "attached",
                "getvar",
                "is-userspace",
            ): "is-userspace: yes",
        }
        self.assertEqual(
            boot_mode.snapshot(lambda *args: commands[args]),
            "fastbootd (Android userspace)",
        )

    def test_conflicting_transports_never_probe_a_device(self):
        commands = {
            ("adb", "devices"): "same\tdevice",
            ("fastboot", "devices"): "same\tfastboot",
        }
        self.assertIn(
            "multiple devices", boot_mode.snapshot(lambda *args: commands[args])
        )

    def test_cli_shows_recovery_without_serial(self):
        commands = {
            ("adb", "devices"): "List of devices attached\nprivate-serial\tdevice",
            ("fastboot", "devices"): "",
            (
                "adb",
                "-s",
                "private-serial",
                "shell",
                "getprop",
                "ro.bootmode",
            ): "recovery",
        }
        stdout = io.StringIO()
        with (
            patch.object(boot_mode.subprocess, "run") as process,
            patch("sys.argv", ["boot_mode.py"]),
            redirect_stdout(stdout),
        ):
            process.side_effect = lambda args, **_: (
                boot_mode.subprocess.CompletedProcess(
                    args, 0, stdout=commands[args], stderr=""
                )
            )
            boot_mode.main()
        self.assertIn("ADB: recovery", stdout.getvalue())
        self.assertNotIn("private-serial", stdout.getvalue())

    def test_empty_and_unavailable_are_distinct(self):
        self.assertIn("neither", boot_mode.snapshot(lambda *_: ""))
        self.assertIn("incomplete", boot_mode.snapshot(lambda *_: None))
