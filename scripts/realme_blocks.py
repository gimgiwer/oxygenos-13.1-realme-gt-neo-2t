"""Reconstruct full RMX3357 block OTA images in transfer-list order."""

import sys
from pathlib import Path
from typing import BinaryIO
from zipfile import ZipFile

BLOCK = 4096


def restore(rows: list[str], size: int, data: BinaryIO, image: BinaryIO) -> None:
    if (
        rows[0] != "4"
        or rows[2:4] != ["0", "0"]
        or not 0 < size <= 3 * 1024**3
        or size % BLOCK
    ):
        raise ValueError("Expected full v4 block OTA")
    image.truncate(size)
    seen = bytearray(size // BLOCK)
    count = 0
    for row in rows[4:]:
        op, ranges = row.split()
        n, *bounds = map(int, ranges.split(","))
        if op not in {"new", "zero", "erase"} or n != len(bounds) or n % 2:
            raise ValueError(row)
        for start, end in zip(bounds[::2], bounds[1::2], strict=True):
            if not 0 <= start < end <= len(seen) or any(seen[start:end]):
                raise ValueError(row)
            seen[start:end] = b"\1" * (end - start)
            if op == "erase":
                continue
            count += end - start
            if op == "new":
                image.seek(start * BLOCK)
                left = (end - start) * BLOCK
                while left:
                    chunk = data.read(min(left, 1024**2))
                    if not chunk:
                        raise ValueError("Truncated block data")
                    image.write(chunk)
                    left -= len(chunk)
    if count != int(rows[1]) or not all(seen) or data.read(1):
        raise ValueError("Inconsistent transfer list")


def main() -> None:
    archive, part, dest = sys.argv[1:]
    with ZipFile(archive) as ota:
        base = part.partition(".")[0]
        sizes = ota.read("dynamic_partitions_op_list").decode().splitlines()
        (size,) = (int(s.split()[2]) for s in sizes if s.startswith(f"resize {base} "))
        rows = ota.read(part + ".transfer.list").decode().splitlines()
        with Path(dest).open("xb") as image:
            restore(rows, size, sys.stdin.buffer, image)


if __name__ == "__main__":
    main()
