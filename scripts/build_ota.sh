#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 2 ]]; then
	echo "Usage: $0 <download cache> <empty work directory>" >&2
	exit 2
fi
cache=$(realpath -e -- "$1")
work=$(realpath -e -- "$2")
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
spec=$PWD/manifests/ota
[[ -d $work && -z $(find "$work" -mindepth 1 -print -quit) ]] || exit 1
(cd "$cache" && sha256sum --strict -c "$spec"/{oneplus-zip,port-inputs}.sha256)
read -r _ name <"$spec/oneplus-zip.sha256"
parts=$(awk '{sub(/\.img$/, "", $2); print $2}' "$spec/oneplus.sha256" | paste -sd, -)
mkdir "$work"/{oneplus,build}
payload-dumper-go -c 4 -p "$parts" -o "$work/oneplus" "$cache/$name"
mapfile -t parts < <(awk '{print $2}' "$spec/port-inputs.sha256")
(cd "$cache" && cat -- "${parts[@]}") | zstd -dc | scripts/build_port.sh "$work/oneplus" "$cache/stock" "$work/build"
