#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Observe an RMX3357 USB mode transition without changing it."""

import argparse
import re
import subprocess
import time

ADB_STATES = {"device", "recovery", "sideload", "offline", "unauthorized", "rescue"}


def query(*args):
    try:
        proc = subprocess.run(
            args,
            capture_output=True,
            text=True,
            errors="replace",
            timeout=3,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if proc.returncode:
        return None
    return proc.stdout + "\n" + proc.stderr


def _devices(output, states):
    return [
        (fields[0], fields[1])
        for line in (output or "").splitlines()
        if len(fields := line.split()) >= 2 and fields[1] in states
    ]


def usb_candidate(serial):
    return not (
        serial.startswith("emulator-")
        or "._adb-tls-connect._tcp" in serial
        or (":" in serial and serial.rsplit(":", 1)[1].isdecimal())
    )


def snapshot(run=query):
    adb_output = run("adb", "devices")
    fastboot_output = run("fastboot", "devices")
    seen_adb = [
        row for row in _devices(adb_output, ADB_STATES) if usb_candidate(row[0])
    ]
    seen_fastboot = [
        row for row in _devices(fastboot_output, {"fastboot"}) if usb_candidate(row[0])
    ]
    if len(seen_adb) + len(seen_fastboot) > 1:
        return "multiple devices or transports; disconnect the extras"
    if seen_fastboot:
        serial, _ = seen_fastboot[0]
        answer = run("fastboot", "-s", serial, "getvar", "is-userspace") or ""
        values = re.findall(
            r"^\s*(?:\(bootloader\)\s*)?is-userspace:\s*(yes|no)\s*$",
            answer,
            re.IGNORECASE | re.MULTILINE,
        )
        values = {value.lower() for value in values}
        if values == {"yes"}:
            return "fastbootd (Android userspace)"
        if values == {"no"}:
            return "fastboot (bootloader)"
        return "fastboot visible; userspace mode not confirmed"
    if seen_adb:
        serial, state = seen_adb[0]
        if state != "device":
            return f"ADB: {state}"
        mode = (
            run("adb", "-s", serial, "shell", "getprop", "ro.bootmode") or ""
        ).strip()
        if mode == "recovery":
            return "ADB: recovery"
        if mode == "fastboot":
            return "ADB reports fastboot mode; Fastboot transport not visible"
        return "ADB: Android"
    if adb_output is None or fastboot_output is None:
        return "transport check incomplete; verify Android Platform Tools and USB permissions"
    return "neither ADB nor Fastboot visible; a disconnect alone does not identify the failure"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--watch",
        type=int,
        default=0,
        metavar="SECONDS",
        help="report changes for up to 120 seconds; use USB, not Wi-Fi",
    )
    args = parser.parse_args()
    if not 0 <= args.watch <= 120:
        parser.error("--watch must be between 0 and 120")
    start = time.monotonic()
    previous = None
    while True:
        state = snapshot()
        if state != previous:
            print(f"{time.monotonic() - start:6.1f}s  {state}", flush=True)
            previous = state
        left = args.watch - (time.monotonic() - start)
        if left <= 0:
            return
        time.sleep(min(left, 1))


if __name__ == "__main__":
    main()
