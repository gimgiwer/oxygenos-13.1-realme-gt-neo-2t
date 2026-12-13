#!/usr/bin/env bash
set -euo pipefail

profile=module-fix
if [[ ${1:-} == --alpha.1 ]]; then
	profile=alpha.1
	shift
elif [[ ${1:-} == --module-fix ]]; then
	shift
fi
if [[ $# != 2 ]]; then
	printf 'Usage: %s [--module-fix or --alpha.1] <partition-image-directory> <output-super.img>\n' "$0" >&2
	exit 2
fi

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
input=$(realpath -e -- "$1")
if [[ -L "$2" ]]; then
	printf 'Refusing symlink output: %s\n' "$2" >&2
	exit 1
fi
output=$(realpath -m -- "$2")
if [[ -e "$output" ]]; then
	printf 'Output already exists: %s\n' "$output" >&2
	exit 1
fi

(
	cd -- "$input"
	sha256sum --strict -c "$repo/manifests/${profile}-partitions.sha256"
)

partitions=(vendor system system_ext product odm my_product my_stock my_manifest
	my_carrier my_region my_engineering my_company my_heytap my_preload my_bigball)
args=(--metadata-size 65536 --metadata-slots 2 --device-size 10200547328
	--block-size 4096 --alignment 524288 --alignment-offset 0 --super-name super
	--group main:10198450176 --sparse)

for partition in "${partitions[@]}"; do
	image="$input/$partition.img"
	fsck.erofs "$image" >/dev/null
	args+=(--partition "$partition:readonly:$(stat -Lc%s -- "$image"):main"
	--image "$partition=$image")
done

temporary=$(mktemp -- "${output}.XXXXXX")
trap 'rm -f -- "$temporary"' EXIT
lpmake "${args[@]}" --output "$temporary"

read -r expected _ <"$repo/manifests/${profile}-super.sha256"
actual=$(sha256sum -- "$temporary")
actual=${actual%% *}
if [[ "$actual" != "$expected" ]]; then
	printf 'Unexpected super SHA-256: %s\n' "$actual" >&2
	exit 1
fi

mv -T --no-clobber -- "$temporary" "$output"
if [[ -e "$temporary" ]]; then
	printf 'Output was created by another process: %s\n' "$output" >&2
	exit 1
fi
printf '%s  %s\n' "$actual" "$output"
