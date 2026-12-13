#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 2 ]]; then
	printf 'Usage: %s <alpha-super.img> <empty-work-directory>\n' "$0" >&2
	exit 2
fi

alpha=$(realpath -e -- "$1")
work=$(realpath -e -- "$2")
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
repo=$PWD
[[ -d $work && -z $(find "$work" -mindepth 1 -print -quit) ]] || exit 1
read -r expected _ <manifests/alpha.1-super.sha256
printf '%s  %s\n' "$expected" "$alpha" | sha256sum --strict -c -

mkdir "$work"/{inputs,extracted_partitions,extracted_ota}
simg2img "$alpha" "$work/raw.img"
lpunpack "$work/raw.img" "$work/inputs"
(cd "$work/inputs" && sha256sum --strict -c "$repo/manifests/alpha.1-partitions.sha256")
rm -- "$work/raw.img"

mv -- "$work/inputs/system_ext.img" "$work/extracted_ota/system_ext.img"
ext=$work/extracted_partitions/system_ext_extracted
fsck.erofs --extract="$ext" "$work/extracted_ota/system_ext.img"
installer=bin/ksu_module_installer.sh
grep -F "  partitions/system_ext/$installer" manifests/alpha.1-overlay.sha256 |
	sed 's|  partitions/system_ext/|  |' | (cd "$ext" && sha256sum --strict -c -)
install -m 755 "partitions/system_ext/$installer" "$ext/$installer"
FIRMWARE_WORKSPACE="$work" SOURCE_DATE_EPOCH=1797181818 \
	EROFS_UUID=a0af781c-a72e-45db-8b5a-8a29e1fca123 \
	python3 scripts/sync_git_diff_to_extracted.py --package system_ext "$work/inputs/system_ext.img"
./scripts/build_super.sh --module-fix "$work/inputs" "$work/super.img"
fsck.erofs --extract="$work/root" "$work/inputs/system.img"
unzip -p "$work/root/system/apex/com.android.runtime.apex" apex_payload.img >"$work/runtime.img"
mkdir "$work/runtime"
debugfs -R "rdump / $work/runtime" "$work/runtime.img"
test -x "$work/runtime/bin/linker64"
