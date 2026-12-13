"""Apply the RMX3357 file manifest without modifying extracted donor files."""

import argparse
import hashlib
import json
import os
import re
import shutil
import sys
import tarfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
SPEC = REPO / "manifests/ota"


def child(root: Path, name: str) -> Path:
    path = Path(name)
    if path.is_absolute() or ".." in path.parts or not path.parts or str(path) != name:
        raise ValueError(f"Invalid path: {name}")
    return root / path


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def unpack(stream: tarfile.TarFile, dest: Path, expected: set[str]) -> None:
    pending = expected.copy()
    for member in stream:
        if (
            not member.isreg()
            or member.name not in pending
            or not re.fullmatch("[0-9a-f]{64}", member.name)
        ):
            raise ValueError(f"Unexpected archive member: {member.name}")
        path = dest / member.name
        source = stream.extractfile(member)
        if source is None:
            raise ValueError(member.name)
        with source, path.open("xb") as output:
            shutil.copyfileobj(source, output)
        if digest(path) != member.name:
            raise ValueError(f"Corrupt input: {member.name}")
        pending.remove(member.name)
    if pending:
        raise ValueError(f"Missing inputs: {len(pending)}")


def files(root: Path) -> dict[str, Path]:
    return {
        str(p.relative_to(root)): p
        for p in root.rglob("*")
        if p.is_symlink() or p.is_file()
    }


def stage(work: Path, stock: Path, plan: dict) -> None:
    donor = work / "donor"
    tree = work / "extracted_partitions"
    tree.mkdir()
    original = files(donor)
    selected = original.copy()
    dirs = {
        str(p.relative_to(donor))
        for p in donor.rglob("*")
        if not p.is_symlink() and p.is_dir()
    }
    for name in plan["remove"]:
        if name in dirs:
            dirs.remove(name)
        else:
            del selected[name]
    dirs.update(plan["directories"])
    selected.update({name: original[src] for name, src in plan["move"].items()})
    selected.update({name: child(stock, src) for name, src in plan["stock"].items()})
    selected.update(
        {name: child(work / "blobs", key) for name, key in plan["external"].items()}
    )
    for line in (SPEC / "overlay.sha256").read_text().splitlines():
        expected, name = line.split("  ", 1)
        src = child(REPO, name)
        if src.is_symlink() or digest(src) != expected:
            raise ValueError(f"Invalid overlay: {name}")
        selected[str(src.relative_to(REPO / "partitions"))] = src
    links = plan["links"].copy()

    def out(name: str) -> Path:
        rel = child(Path("."), name)
        return tree / (rel.parts[0] + "_extracted") / Path(*rel.parts[1:])

    for name in sorted(dirs):
        out(name).mkdir()
    for name, src in sorted(selected.items()):
        if name in links:
            continue
        if src.is_symlink():
            links[name] = os.readlink(src)
        else:
            dest = out(name)
            if not src.is_file() or dest.exists():
                raise ValueError(name)
            shutil.copyfile(src, dest)
    # Create links last so no file write can follow an Android absolute link.
    for name, link in sorted(links.items()):
        dest = out(name)
        if not dest.parent.resolve().is_relative_to(tree.resolve()):
            raise ValueError(name)
        dest.symlink_to(link)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    parser.add_argument("stock", type=Path)
    args = parser.parse_args()
    plan = json.loads((SPEC / "changes.json").read_text())
    blobs = args.work / "blobs"
    blobs.mkdir()
    with tarfile.open(mode="r|", fileobj=sys.stdin.buffer) as archive:
        unpack(archive, blobs, set(plan["external"].values()))
    stage(args.work, args.stock, plan)


if __name__ == "__main__":
    main()
