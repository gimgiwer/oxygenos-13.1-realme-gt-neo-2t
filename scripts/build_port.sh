#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 3 ]]; then
	echo "Usage: $0 <OnePlus partition directory> <RMX3357 kit> <empty work directory>" >&2
	exit 2
fi
ota=$(realpath -e -- "$1")
stock=$(realpath -e -- "$2")
work=$(realpath -e -- "$3")
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
repo=$PWD
spec=$repo/manifests/ota
[[ -d $work && -z $(find "$work" -mindepth 1 -print -quit) ]] || exit 1
(cd "$ota" && sha256sum --strict -c "$spec/oneplus.sha256")
(cd "$stock" && grep -E '  (vendor|odm)\.img$' "$spec/realme.sha256" | sha256sum --strict -c -)
(cd "$stock/files" && sha256sum --strict --quiet -c "$spec/stock-files.sha256")
mkdir "$work"/{inputs,donor}
ln -s "$ota" "$work/extracted_ota"
for part in vendor odm; do
	ln -s "$stock/$part.img" "$work/inputs/$part.img"
done
for part in my_company my_engineering; do
	ln -s "$ota/$part.img" "$work/inputs/$part.img"
done

while read -r part _; do
	fsck.erofs --extract="$work/donor/$part" "$ota/$part.img" </dev/null
done <"$spec/erofs.txt"
python3 scripts/prepare_port.py "$work" "$stock/files"
# Only these two trees were created by this invocation.
rm -r -- "${work:?}/donor" "${work:?}/blobs"

while read -r part uuid epoch; do
	FIRMWARE_WORKSPACE="$work" SOURCE_DATE_EPOCH="$epoch" EROFS_UUID="$uuid" \
		python3 scripts/sync_git_diff_to_extracted.py --package "$part" "$work/inputs/$part.img" </dev/null
	grep -F "  $part.img" manifests/module-fix-partitions.sha256 |
		(cd "$work/inputs" && sha256sum --strict -c -)
done <"$spec/erofs.txt"
./scripts/build_super.sh --module-fix "$work/inputs" "$work/super.img"
fsck.erofs --extract="$work/root" "$work/inputs/system.img"
unzip -p "$work/root/system/apex/com.android.runtime.apex" apex_payload.img >"$work/runtime.img"
mkdir "$work/runtime"
(cd "$work" && debugfs -R 'rdump / runtime' runtime.img)
test -x "$work/runtime/bin/linker64"
