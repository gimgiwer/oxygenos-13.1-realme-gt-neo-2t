#!/usr/bin/env python3
"""
CI Validation Suite for OxygenOS 13 Port (Realme GT Neo 2T - RMX3357).
Validates XML manifests, Android build.prop files, JSON manifests, and Shell scripts.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path


class CIValidator:
    def __init__(self, root_dir: Path, is_github_actions: bool = False, verbose: bool = False):
        self.root_dir = root_dir.resolve()
        self.is_github_actions = is_github_actions
        self.verbose = verbose
        self.errors = []
        self.warnings = []

    def log_group_start(self, title: str):
        if self.is_github_actions:
            print(f"::group::{title}", flush=True)
        else:
            print(f"\n\033[1;34m=== {title} ===\033[0m", flush=True)

    def log_group_end(self):
        if self.is_github_actions:
            print("::endgroup::", flush=True)

    def add_error(self, file_path: Path, message: str, line: int = 0):
        rel_path = file_path.relative_to(self.root_dir)
        self.errors.append((str(rel_path), line, message))
        if self.is_github_actions:
            line_str = f",line={line}" if line > 0 else ""
            escaped_msg = message.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
            print(f"::error file={rel_path}{line_str}::{escaped_msg}", flush=True)
        else:
            loc = f":{line}" if line > 0 else ""
            print(f"\033[1;31m[ERROR]\033[0m {rel_path}{loc}: {message}", flush=True)

    def add_warning(self, file_path: Path, message: str, line: int = 0):
        rel_path = file_path.relative_to(self.root_dir)
        self.warnings.append((str(rel_path), line, message))
        if self.is_github_actions:
            line_str = f",line={line}" if line > 0 else ""
            escaped_msg = message.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
            print(f"::warning file={rel_path}{line_str}::{escaped_msg}", flush=True)
        else:
            loc = f":{line}" if line > 0 else ""
            print(f"\033[1;33m[WARN]\033[0m {rel_path}{loc}: {message}", flush=True)

    def validate_xml_files(self) -> int:
        self.log_group_start("Validating XML Manifests & Feature Configurations")
        xml_files = sorted([p for p in self.root_dir.rglob("*.xml") if ".git" not in p.parts])
        count = len(xml_files)
        valid = 0

        for p in xml_files:
            try:
                ET.parse(str(p))
                valid += 1
                if self.verbose:
                    print(f"[OK] {p.relative_to(self.root_dir)}")
            except ET.ParseError as pe:
                self.add_error(p, f"XML Syntax Error: {pe.msg}", line=pe.position[0])
            except Exception as e:
                self.add_error(p, f"Failed to read/parse XML: {e}")

        self.log_group_end()
        return count

    def validate_build_props(self) -> int:
        self.log_group_start("Validating Android Property Files (build.prop)")
        prop_files = sorted(list(set(
            [p for p in self.root_dir.rglob("*build.prop") if ".git" not in p.parts] +
            [p for p in self.root_dir.rglob("*.prop") if ".git" not in p.parts]
        )))
        count = len(prop_files)

        for p in prop_files:
            rel = p.relative_to(self.root_dir)
            seen_keys = {}
            has_error = False

            try:
                # Check for UTF-8 Byte Order Mark (BOM) forbidden by Android property_service
                with open(p, "rb") as bf:
                    header = bf.read(3)
                    if header == b"\xef\xbb\xbf":
                        self.add_error(p, "Byte Order Mark (BOM) detected; Android property_service strictly forbids BOM", 1)
                        has_error = True

                with open(p, "r", encoding="utf-8", errors="strict", newline="") as f:
                    for line_num, line in enumerate(f, start=1):
                        if "\r" in line:
                            self.add_error(p, "CRLF (Windows line endings) detected; Android properties require LF", line_num)
                            has_error = True

                        stripped = line.strip()
                        if not stripped or stripped.startswith("#"):
                            continue

                        if stripped.startswith("="):
                            self.add_error(p, f"Empty property key before '=' operator: '{stripped}'", line_num)
                            has_error = True
                            continue

                        if "=" not in line:
                            self.add_error(p, f"Malformed line without '=' operator: '{stripped}'", line_num)
                            has_error = True
                            continue

                        key_part, val_part = line.split("=", 1)

                        # Strict Android build.prop syntax: no spaces around '='
                        if key_part != key_part.rstrip(" \t"):
                            self.add_error(
                                p,
                                f"Trailing whitespace before '=' in key '{key_part.strip()}'",
                                line_num,
                            )
                            has_error = True

                        if key_part != key_part.lstrip(" \t"):
                            self.add_error(
                                p,
                                f"Leading whitespace in key '{key_part.strip()}'",
                                line_num,
                            )
                            has_error = True

                        if val_part.startswith(" ") or val_part.startswith("\t"):
                            self.add_error(
                                p,
                                f"Leading whitespace after '=' in property value for key '{key_part.strip()}'",
                                line_num,
                            )
                            has_error = True

                        key_name = key_part.strip()
                        if key_name in seen_keys:
                            first_line = seen_keys[key_name]
                            self.add_error(
                                p,
                                f"Duplicate property key '{key_name}' (previously defined at line {first_line})",
                                line_num,
                            )
                            has_error = True
                        else:
                            seen_keys[key_name] = line_num

                if not has_error and self.verbose:
                    print(f"[OK] {rel} ({len(seen_keys)} properties)")

            except UnicodeDecodeError as ue:
                self.add_error(p, f"File encoding error (not UTF-8): {ue}")
            except Exception as e:
                self.add_error(p, f"Unable to process property file: {e}")

        self.log_group_end()
        return count

    def validate_json_manifests(self) -> int:
        self.log_group_start("Validating JSON Manifests & Geometries")
        json_files = sorted([p for p in self.root_dir.rglob("*.json") if ".git" not in p.parts])
        count = len(json_files)

        for p in json_files:
            rel = p.relative_to(self.root_dir)
            try:
                with open(p, "r", encoding="utf-8") as f:
                    data = json.load(f)
                if self.verbose:
                    print(f"[OK] {rel} (type: {type(data).__name__})")
            except json.JSONDecodeError as jde:
                self.add_error(p, f"JSON Syntax Error: {jde.msg}", line=jde.lineno)
            except Exception as e:
                self.add_error(p, f"Unable to parse JSON file: {e}")

        self.log_group_end()
        return count

    def validate_shell_scripts(self) -> int:
        self.log_group_start("Validating Shell Scripts (bash -n)")
        scripts_dir = self.root_dir / "scripts"
        if not scripts_dir.is_dir():
            self.log_group_end()
            return 0

        sh_files = sorted([p for p in scripts_dir.rglob("*.sh")])
        count = len(sh_files)
        bash_bin = shutil.which("bash")

        if not bash_bin:
            self.add_warning(scripts_dir, "Bash interpreter not found on PATH; skipping 'bash -n'")
            self.log_group_end()
            return count

        for p in sh_files:
            rel = p.relative_to(self.root_dir)
            proc = subprocess.run([bash_bin, "-n", str(p)], capture_output=True, text=True)
            if proc.returncode != 0:
                err_msg = proc.stderr.strip() or "Syntax error detected"
                self.add_error(p, f"Bash syntax check failed:\n{err_msg}")
            else:
                if self.verbose:
                    print(f"[OK] {rel}")

        self.log_group_end()
        return count


def main():
    parser = argparse.ArgumentParser(description="OxygenOS 13 Port CI Validator")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Repository root directory (default: parent of script dir)",
    )
    parser.add_argument(
        "--verbose",
        "-v",
        action="store_true",
        help="Display detailed verification progress",
    )
    args = parser.parse_args()

    start_time = time.time()
    is_gha = os.environ.get("GITHUB_ACTIONS") == "true"
    validator = CIValidator(root_dir=args.root, is_github_actions=is_gha, verbose=args.verbose)

    print(f"\033[1;36m>>> Starting OxygenOS 13 Port CI Validation Suite <<<\033[0m")
    print(f"Target repository root: {validator.root_dir}")

    total_xml = validator.validate_xml_files()
    total_props = validator.validate_build_props()
    total_jsons = validator.validate_json_manifests()
    total_shs = validator.validate_shell_scripts()

    duration = time.time() - start_time

    print("\n" + "=" * 60)
    print("\033[1;37mVALIDATION SUMMARY\033[0m")
    print("=" * 60)
    print(f"  * XML Manifests Checked:   {total_xml:>4}")
    print(f"  * Android Props Checked:   {total_props:>4}")
    print(f"  * JSON Manifests Checked:  {total_jsons:>4}")
    print(f"  * Shell Scripts Checked:   {total_shs:>4}")
    print(f"  * Execution Elapsed:       {duration:.2f}s")
    print(f"  * Total Errors Detected:   {len(validator.errors):>4}")
    print(f"  * Total Warnings:          {len(validator.warnings):>4}")
    print("=" * 60)

    if validator.errors:
        print("\n\033[1;31mFAILED: The following validation errors must be resolved:\033[0m")
        for f, line, msg in validator.errors:
            loc = f":{line}" if line > 0 else ""
            print(f"  - {f}{loc}: {msg}")
        sys.exit(1)

    print("\n\033[1;32mSUCCESS: All manifests, build.prop files, JSON, and scripts passed validation 100%!\033[0m\n")
    sys.exit(0)


if __name__ == "__main__":
    main()
