#!/usr/bin/env python3
"""
Synchronizes all staging files and customizations from port-git-diff/partitions/
into extracted_partitions/ ensuring 100% deterministic file modes, ownership,
SELinux extended attributes (security.selinux), and POSIX capabilities
(security.capability) before EROFS / super.img repackaging.
"""

import contextlib
import hashlib
import mmap
import os
import re
import shutil
import stat
import struct
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
from pathlib import Path

BASE_DIR = Path(os.environ.get("FIRMWARE_WORKSPACE", Path(__file__).resolve().parents[1]))
GIT_PART_DIR = Path(__file__).resolve().parents[1] / "partitions"
EXT_PART_DIR = BASE_DIR / "extracted_partitions"
OTA_DIR = BASE_DIR / "extracted_ota"

PARTITION_MAP = {
    "my_bigball": "my_bigball_extracted",
    "my_carrier": "my_carrier_extracted",
    "my_heytap": "my_heytap_extracted",
    "my_manifest": "my_manifest_extracted",
    "my_preload": "my_preload_extracted",
    "my_product": "my_product_extracted",
    "my_region": "my_region_extracted",
    "my_stock": "my_stock_extracted",
    "product": "product_extracted",
    "system": "system_extracted",
    "system_ext": "system_ext_extracted",
}

DEFAULT_SELINUX_LABEL = b"u:object_r:system_file:s0"

EROFS_SUPER_MAGIC_V1 = 0xE0F5E1E2
EROFS_XATTR_PREFIX_MAP = {
    0: b"",
    1: b"system.posix_acl_access",
    2: b"system.posix_acl_default",
    4: b"trusted.",
    6: b"security.",
}


def set_selinux(target_path: Path, label: bytes):
    with contextlib.suppress(OSError):
        os.setxattr(str(target_path), "security.selinux", label, follow_symlinks=False)


def get_selinux(target_path: Path):
    try:
        return os.getxattr(str(target_path), "security.selinux", follow_symlinks=False)
    except OSError:
        return None


def sha256_file(path: Path) -> bytes:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(131072)
            if not chunk:
                break
            h.update(chunk)
    return h.digest()


def sync_partitions():
    print("======================================================================")
    print(" Synchronizing port-git-diff/partitions/ -> extracted_partitions/     ")
    print("======================================================================")

    total_copied = 0
    total_xattrs = 0

    for git_name, ext_name in PARTITION_MAP.items():
        src_base = GIT_PART_DIR / git_name
        dst_base = EXT_PART_DIR / ext_name

        if not src_base.is_dir():
            print(f"[*] Skipping {git_name} (no git source dir)")
            continue

        if not dst_base.is_dir():
            print(f"[-] Destination {dst_base} does not exist! Creating...")
            dst_base.mkdir(parents=True, exist_ok=True)

        print(f">>> Syncing {git_name} -> {ext_name}...")
        part_copied = 0

        for root, dirs, files in os.walk(src_base):
            rel_dir = Path(root).relative_to(src_base)
            target_dir = dst_base / rel_dir
            target_dir.mkdir(parents=True, exist_ok=True)

            # Ensure directory permissions and SELinux label
            target_dir.chmod(0o755)
            if get_selinux(target_dir) is None:
                set_selinux(target_dir, DEFAULT_SELINUX_LABEL)
                total_xattrs += 1

            for f in files:
                src_file = Path(root) / f
                dst_file = target_dir / f

                # Handle symlinks
                if src_file.is_symlink():
                    link_target = os.readlink(src_file)
                    if dst_file.is_symlink() or dst_file.exists():
                        dst_file.unlink()
                    os.symlink(link_target, dst_file)
                    set_selinux(dst_file, DEFAULT_SELINUX_LABEL)
                    part_copied += 1
                    continue

                # Regular file copy via deterministic SHA-256 comparison
                need_copy = False
                if not dst_file.exists() or dst_file.is_symlink():
                    need_copy = True
                else:
                    if (
                        src_file.stat().st_size != dst_file.stat().st_size
                        or sha256_file(src_file) != sha256_file(dst_file)
                    ):
                        need_copy = True

                if need_copy:
                    if dst_file.is_symlink():
                        dst_file.unlink()
                    shutil.copy2(src_file, dst_file)
                    part_copied += 1

                # Set appropriate executable or regular permissions
                if "/bin/" in str(dst_file) or dst_file.name.endswith(".sh"):
                    dst_file.chmod(0o755)
                else:
                    dst_file.chmod(0o644)

                # Ensure SELinux attribute is set
                cur_label = get_selinux(dst_file)
                if cur_label is None:
                    set_selinux(dst_file, DEFAULT_SELINUX_LABEL)
                    total_xattrs += 1

        print(f"    [OK] {git_name}: synced {part_copied} files")
        total_copied += part_copied

    # Ensure all product overlays have proper mode and SELinux label
    prod_overlay_dir = EXT_PART_DIR / "product_extracted" / "overlay"
    if prod_overlay_dir.is_dir():
        print(">>> Hardening permissions & SELinux contexts on /product/overlay/...")
        for root, dirs, files in os.walk(prod_overlay_dir):
            for d in dirs:
                dp = Path(root) / d
                dp.chmod(0o755)
                set_selinux(dp, DEFAULT_SELINUX_LABEL)
            for f in files:
                fp = Path(root) / f
                fp.chmod(0o644)
                set_selinux(fp, DEFAULT_SELINUX_LABEL)

    # Purge phantom media files
    phantom_files = [
        EXT_PART_DIR / "my_preload_extracted" / "media" / "Music" / "It_is_realme.mp3",
        EXT_PART_DIR / "system_ext_extracted" / "media" / "audio" / "ringtones" / "It_is_realme.mp3",
    ]
    for pf in phantom_files:
        if pf.exists():
            pf.unlink()
            print(f">>> Purged phantom media file: {pf}")

    print("======================================================================")
    print(f"[SUCCESS] Partition sync complete: {total_copied} files synced, {total_xattrs} labels set.")
    print("======================================================================")


def _read_erofs_xattr_entry(mm: mmap.mmap, pos: int):
    e_name_len, e_name_index, e_value_size = struct.unpack_from("<BBH", mm, pos)
    name_bytes = mm[pos + 4 : pos + 4 + e_name_len]
    val_bytes = mm[pos + 4 + e_name_len : pos + 4 + e_name_len + e_value_size]
    prefix = EROFS_XATTR_PREFIX_MAP.get(e_name_index, b"")
    full_name = (prefix + name_bytes).decode("latin1")
    total_len = (4 + e_name_len + e_value_size + 3) & ~3
    return full_name, val_bytes, total_len


def parse_donor_erofs_metadata(img_path: Path) -> dict:
    """
    Parses an on-disk EROFS image directly via mmap and returns a dictionary:
    rel_path -> (uid, gid, mode_perms, selinux_label_str, capability_bytes_or_None)
    """
    metadata = {}
    if not img_path.is_file():
        return metadata

    with open(img_path, "rb") as f:
        mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        sb = mm[1024 : 1024 + 128]
        magic, = struct.unpack_from("<I", sb, 0)
        if magic != EROFS_SUPER_MAGIC_V1:
            mm.close()
            raise ValueError(f"{img_path} is not a valid EROFS image (magic={hex(magic)})")

        blkszbits = sb[12]
        blksz = 1 << blkszbits
        root_nid, = struct.unpack_from("<H", sb, 14)
        meta_blk, xattr_blk = struct.unpack_from("<II", sb, 40)

        def read_inode(nid: int):
            pos = meta_blk * blksz + nid * 32
            i_format, i_xattr_icount = struct.unpack_from("<HH", mm, pos)
            is_ext = (i_format & 1) != 0
            datalayout = (i_format >> 1) & 0x7
            if is_ext:
                (
                    i_mode,
                    _i_nb,
                    i_size,
                    i_u,
                    _i_ino,
                    i_uid,
                    i_gid,
                    _i_mtime,
                    _i_mtime_nsec,
                    _i_nlink,
                ) = struct.unpack_from("<HHQIIIIQII", mm, pos + 4)
                isz = 64
            else:
                (
                    i_mode,
                    _i_nlink,
                    i_size,
                    _i_reserved,
                    i_u,
                    _i_ino,
                    i_uid,
                    i_gid,
                    _i_reserved2,
                ) = struct.unpack_from("<HHIIIIHHI", mm, pos + 4)
                isz = 32

            xsz = (12 + (i_xattr_icount - 1) * 4) if i_xattr_icount > 0 else 0
            xattrs = {}
            if i_xattr_icount > 0:
                xpos = pos + isz
                h_shared_count = mm[xpos + 4]
                cur = xpos + 12
                for _ in range(h_shared_count):
                    sh_id, = struct.unpack_from("<I", mm, cur)
                    sh_pos = xattr_blk * blksz + sh_id * 4
                    k, v, _ = _read_erofs_xattr_entry(mm, sh_pos)
                    xattrs[k] = v
                    cur += 4
                ibody_end = pos + isz + xsz
                while cur < ibody_end:
                    k, v, step = _read_erofs_xattr_entry(mm, cur)
                    xattrs[k] = v
                    cur += step
            return pos, isz, xsz, datalayout, i_mode, i_uid, i_gid, i_size, i_u, xattrs

        def read_dir_data(pos: int, isz: int, xsz: int, datalayout: int, i_size: int, i_u: int) -> bytes:
            if datalayout == 0:  # EROFS_INODE_FLAT_PLAIN
                return mm[i_u * blksz : i_u * blksz + i_size]
            elif datalayout == 2:  # EROFS_INODE_FLAT_INLINE
                nblocks = i_size // blksz
                tail_size = i_size % blksz
                out = bytearray()
                if nblocks > 0:
                    out.extend(mm[i_u * blksz : (i_u + nblocks) * blksz])
                if tail_size > 0:
                    inl_pos = pos + isz + xsz
                    out.extend(mm[inl_pos : inl_pos + tail_size])
                return bytes(out)
            else:
                raise ValueError(f"Unsupported directory datalayout {datalayout}")

        def walk_dir(nid: int, rel_path: str):
            pos, isz, xsz, datalayout, i_mode, i_uid, i_gid, i_size, i_u, xattrs = read_inode(nid)
            selinux_raw = xattrs.get("security.selinux", b"")
            selinux_str = selinux_raw.rstrip(b"\x00").decode("latin1") if selinux_raw else ""
            cap_bytes = xattrs.get("security.capability", None)
            metadata[rel_path] = (i_uid, i_gid, i_mode & 0o7777, selinux_str, cap_bytes)

            if stat.S_ISDIR(i_mode):
                dir_bytes = read_dir_data(pos, isz, xsz, datalayout, i_size, i_u)
                off = 0
                while off < len(dir_bytes):
                    blk = dir_bytes[off : off + blksz]
                    if len(blk) < 12:
                        break
                    first_nameoff, = struct.unpack_from("<H", blk, 8)
                    ndirents = first_nameoff // 12
                    for idx in range(ndirents):
                        d_nid, d_nameoff, _d_type = struct.unpack_from("<QHB", blk, idx * 12)
                        end_off = (
                            struct.unpack_from("<H", blk, (idx + 1) * 12 + 8)[0]
                            if idx + 1 < ndirents
                            else len(blk)
                        )
                        name = blk[d_nameoff:end_off].rstrip(b"\x00").decode("utf-8", errors="surrogateescape")
                        if name in ("", ".", ".."):
                            continue
                        child_rel = name if rel_path == "." else f"{rel_path}/{name}"
                        walk_dir(d_nid, child_rel)
                    off += blksz

        walk_dir(root_nid, ".")
        mm.close()

    return metadata


_COMPILED_FC_RULES = None


def load_file_contexts():
    global _COMPILED_FC_RULES
    if _COMPILED_FC_RULES is not None:
        return _COMPILED_FC_RULES

    fc_paths = [
        EXT_PART_DIR / "system_extracted" / "system" / "etc" / "selinux" / "plat_file_contexts",
        EXT_PART_DIR / "system_ext_extracted" / "etc" / "selinux" / "system_ext_file_contexts",
        EXT_PART_DIR / "product_extracted" / "etc" / "selinux" / "product_file_contexts",
    ]
    rules = []
    for p in fc_paths:
        if not p.is_file():
            continue
        for line in p.read_text(encoding="utf-8", errors="replace").splitlines():
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            parts = s.split()
            if len(parts) == 2:
                pat, ctx = parts[0], parts[1]
                ftype = None
            elif len(parts) == 3:
                pat, ftype, ctx = parts[0], parts[1], parts[2]
            else:
                continue
            try:
                rx = re.compile(f"^(?:{pat})$")
                rules.append((rx, ftype, ctx, pat))
            except re.error:
                continue

    # Reverse order so bottom-most (most specific in Android file_contexts) matches first
    rules.reverse()
    _COMPILED_FC_RULES = rules
    return _COMPILED_FC_RULES


def resolve_fallback_metadata(part_name: str, rel_path: str, is_dir: bool, is_symlink: bool):
    p = rel_path.lstrip("./")
    if p in ("", "."):
        uid, gid = 0, 0
        mode = 0o755
    elif is_symlink:
        uid, gid = 0, 0
        mode = 0o777
    elif is_dir:
        uid = 0
        gid = 2000 if (p in ("bin", "system/bin") or p.startswith(("bin/", "system/bin/"))) else 0
        mode = 0o755
    else:
        is_bin = (
            p.startswith(("bin/", "system/bin/"))
            or "/bin/" in f"/{p}"
        )
        uid = 0
        gid = 2000 if is_bin else 0
        mode = 0o755 if (is_bin or p.endswith(".sh")) else 0o644

    # Partition-aware explicit overrides
    if part_name == "my_manifest" and p == "build.prop":
        return uid, gid, mode, "u:object_r:vendor_file:s0", None
    if part_name.startswith("my_") and (p == "overlay" or p.startswith("overlay/")):
        return uid, gid, mode, "u:object_r:vendor_overlay_file:s0", None

    # Construct lookup paths for file_contexts matching
    if part_name == "system":
        candidates = ["/" if p in ("", ".") else f"/{p}"]
    elif part_name in ("system_ext", "product", "vendor", "odm"):
        if p in ("", "."):
            candidates = [f"/{part_name}", f"/system/{part_name}"]
        else:
            candidates = [f"/{part_name}/{p}", f"/system/{part_name}/{p}"]
    else:
        candidates = [f"/{part_name}" if p in ("", ".") else f"/{part_name}/{p}"]

    is_reg = not is_dir and not is_symlink
    rules = load_file_contexts()
    for cand in candidates:
        for rx, ftype, ctx, _pat in rules:
            if ftype == "--" and not is_reg:
                continue
            if ftype == "-d" and not is_dir:
                continue
            if ftype == "-l" and not is_symlink:
                continue
            if rx.match(cand):
                # Avoid labeling non-system partitions or /mnt subdirectories as rootfs
                if ctx == "u:object_r:rootfs:s0" and (part_name != "system" or p.startswith("mnt/")):
                    continue
                return uid, gid, mode, ctx, None

    return uid, gid, mode, "u:object_r:system_file:s0", None


def _make_pax_record(key: str, val_bytes: bytes) -> bytes:
    suffix = b" " + key.encode("utf-8") + b"=" + val_bytes + b"\n"
    length = len(suffix) + 1
    while True:
        s_len = str(length).encode("ascii")
        total = len(s_len) + len(suffix)
        if total == length:
            return s_len + suffix
        length = total


def _write_raw_pax_entry(tar_obj: tarfile.TarFile, ti: tarfile.TarInfo, pax_bytes_dict: dict, fileobj=None):
    """
    Writes a raw PAX extended header block (type 'x') with unmangled binary xattr bytes
    followed by a USTAR header block and optional file content directly to tar_obj.fileobj.
    """
    raw_stream = tar_obj.fileobj
    payload = b"".join(_make_pax_record(k, v) for k, v in pax_bytes_dict.items())

    xhd = tarfile.TarInfo()
    base_name = os.path.basename(ti.name.rstrip("/")) or "root"
    xhd.name = f"PaxHeaders.0/{base_name}"[:100]
    xhd.type = tarfile.XHDTYPE
    xhd.mode = 0o644
    xhd.uid = 0
    xhd.gid = 0
    xhd.size = len(payload)
    xhd.mtime = ti.mtime
    xhd_buf = xhd.tobuf(tarfile.USTAR_FORMAT)
    raw_stream.write(xhd_buf)
    tar_obj.offset += len(xhd_buf)

    raw_stream.write(payload)
    tar_obj.offset += len(payload)
    rem = len(payload) % 512
    if rem:
        pad = b"\x00" * (512 - rem)
        raw_stream.write(pad)
        tar_obj.offset += len(pad)

    # Clear pax_headers on ti so tobuf(PAX_FORMAT) emits a single clean header block
    ti.pax_headers = {}
    hdr_buf = ti.tobuf(tarfile.PAX_FORMAT)
    raw_stream.write(hdr_buf)
    tar_obj.offset += len(hdr_buf)

    if fileobj is not None and ti.size > 0:
        copied = 0
        while copied < ti.size:
            chunk = fileobj.read(min(65536, ti.size - copied))
            if not chunk:
                raise OSError(f"Unexpected EOF while streaming {ti.name}")
            raw_stream.write(chunk)
            copied += len(chunk)
        tar_obj.offset += copied
        f_rem = ti.size % 512
        if f_rem:
            f_pad = b"\x00" * (512 - f_rem)
            raw_stream.write(f_pad)
            tar_obj.offset += len(f_pad)


def package_partition_erofs(part_name: str, output_img: Path):
    build_timestamp = int(os.environ.get("SOURCE_DATE_EPOCH", time.time()))
    if output_img.exists() or output_img.is_symlink():
        raise FileExistsError(output_img)

    clean_name = part_name.replace(".img", "")
    src_dir_name = PARTITION_MAP.get(clean_name, f"{clean_name}_extracted")
    src_dir = EXT_PART_DIR / src_dir_name
    if not src_dir.is_dir():
        print(f"[-] Error: Source directory {src_dir} does not exist!")
        sys.exit(1)

    donor_img = OTA_DIR / f"{clean_name}.img"
    donor_meta = parse_donor_erofs_metadata(donor_img)
    print(
        f">>> Packaging {clean_name} partition to {output_img} "
        f"(donor metadata entries: {len(donor_meta)})..."
    )

    stream_errors = []
    stream_complete = threading.Event()

    def get_meta(rel_path: str, is_dir: bool, is_symlink: bool):
        if rel_path in donor_meta:
            uid, gid, mode, selinux, cap = donor_meta[rel_path]
            if not selinux:
                _, _, _, selinux, _ = resolve_fallback_metadata(clean_name, rel_path, is_dir, is_symlink)
            return uid, gid, mode, selinux, cap
        return resolve_fallback_metadata(clean_name, rel_path, is_dir, is_symlink)

    def emit_tar_entry(t: tarfile.TarFile, rel_path: str, fs_path: Path, is_dir: bool, is_symlink: bool):
        uid, gid, mode, selinux, cap_bytes = get_meta(rel_path, is_dir, is_symlink)
        ti = tarfile.TarInfo(name=rel_path)
        ti.uid = uid
        ti.gid = gid
        ti.uname = ""
        ti.gname = ""
        ti.mtime = build_timestamp

        if is_symlink:
            ti.type = tarfile.SYMTYPE
            ti.mode = mode
            ti.linkname = os.readlink(fs_path)
            ti.size = 0
        elif is_dir:
            ti.type = tarfile.DIRTYPE
            ti.mode = mode
            ti.size = 0
        else:
            ti.type = tarfile.REGTYPE
            ti.mode = mode
            ti.size = fs_path.stat().st_size

        if cap_bytes is not None:
            pax_bytes = {
                "SCHILY.xattr.security.selinux": selinux.encode("ascii"),
                "SCHILY.xattr.security.capability": cap_bytes,
            }
            if ti.type == tarfile.REGTYPE:
                with open(fs_path, "rb") as content:
                    _write_raw_pax_entry(t, ti, pax_bytes, content)
            else:
                _write_raw_pax_entry(t, ti, pax_bytes, None)
        else:
            ti.pax_headers = {"SCHILY.xattr.security.selinux": selinux}
            if ti.type == tarfile.REGTYPE:
                with open(fs_path, "rb") as content:
                    t.addfile(ti, content)
            else:
                t.addfile(ti)

    def stream_tar(fifo_path: Path):
        try:
            with tarfile.open(fifo_path, mode="w|", format=tarfile.PAX_FORMAT) as t:
                # 1. Emit explicit root directory entry "." FIRST so "/" is never 0777 unlabeled
                emit_tar_entry(t, ".", src_dir, is_dir=True, is_symlink=False)

                # 2. Walk source tree deterministically
                for root, dirs, files in os.walk(src_dir):
                    dirs.sort()
                    files.sort()
                    rel_dir = Path(root).relative_to(src_dir)

                    for d in list(dirs):
                        dp = Path(root) / d
                        rel = d if str(rel_dir) == "." else (rel_dir / d).as_posix()
                        if dp.is_symlink():
                            emit_tar_entry(t, rel, dp, is_dir=False, is_symlink=True)
                            dirs.remove(d)
                        else:
                            emit_tar_entry(t, rel, dp, is_dir=True, is_symlink=False)

                    for f in files:
                        fp = Path(root) / f
                        rel = f if str(rel_dir) == "." else (rel_dir / f).as_posix()
                        is_lnk = fp.is_symlink()
                        emit_tar_entry(t, rel, fp, is_dir=False, is_symlink=is_lnk)
            stream_complete.set()
        except (OSError, ValueError, tarfile.TarError, struct.error) as e:
            stream_errors.append(e)
            print(f"[-] Exception in stream_tar for {clean_name}: {e}", file=sys.stderr)

    with tempfile.TemporaryDirectory(dir=output_img.parent) as temp_dir:
        fifo_path = Path(temp_dir) / "input.tar"
        temp_image = Path(temp_dir) / "partition.img"
        os.mkfifo(fifo_path)
        writer_thread = threading.Thread(target=stream_tar, args=(fifo_path,), daemon=True)
        writer_thread.start()
        proc = subprocess.run(
            [
                "mkfs.erofs",
                "-z",
                "lz4hc",
                "-T",
                str(build_timestamp),
                *(["-U", os.environ["EROFS_UUID"]] if os.environ.get("EROFS_UUID") else []),
                "--tar=f",
                str(temp_image),
                str(fifo_path),
            ],
            check=False,
            capture_output=True,
            text=True,
        )
        writer_thread.join(timeout=60)

        if stream_errors or writer_thread.is_alive() or not stream_complete.is_set():
            detail = stream_errors[0] if stream_errors else "writer failed or timed out"
            print(f"[-] TAR streaming failed for {clean_name}: {detail}", file=sys.stderr)
            sys.exit(1)

        if proc.returncode != 0:
            print(
                f"[-] mkfs.erofs failed for {clean_name} with code {proc.returncode}:\n{proc.stderr}",
                file=sys.stderr,
            )
            sys.exit(proc.returncode)

        os.link(temp_image, output_img)

    print(f"    [OK] {output_img.name} packaged ({output_img.stat().st_size} bytes)")


def package_product_erofs(output_img: Path):
    package_partition_erofs("product", output_img)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--package-product":
        package_partition_erofs("product", Path(sys.argv[2]))
    elif len(sys.argv) == 4 and sys.argv[1] == "--package" and sys.argv[2] in PARTITION_MAP:
        package_partition_erofs(sys.argv[2], Path(sys.argv[3]))
    elif sys.argv[1:] == ["--sync"] and os.environ.get("FIRMWARE_WORKSPACE"):
        sync_partitions()
    else:
        sys.exit("Provide --package PARTITION OUTPUT or set FIRMWARE_WORKSPACE and use --sync")
