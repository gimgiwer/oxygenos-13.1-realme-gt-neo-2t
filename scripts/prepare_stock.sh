#!/usr/bin/env bash
set -euo pipefail

cache=$(realpath -e -- "${1:?Specify a download cache}")
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
spec=$PWD/manifests/ota
verify_stock() {
	(cd "$1" && grep -E '  (vendor|odm)\.img$' "$spec/realme.sha256" | sha256sum --strict -c -)
	(cd "$1/files" && sha256sum --strict --quiet -c "$spec/stock-files.sha256")
}
if [[ -e $cache/stock ]]; then
	verify_stock "$cache/stock"
	exit 0
fi
tmp=$(mktemp -d "$cache/.realme.XXXXXXXX")
trap 'rm -rf -- "${tmp:?}"' EXIT
mkdir "$tmp/stock"
if [[ $# == 2 ]]; then
	zip=$(realpath -e -- "$2")
	read -r hash _ <"$spec/realme-zip.sha256"
	printf '%s  %s\n' "$hash" "$zip" | sha256sum --strict -c -
	mkdir "$tmp/parts" "$tmp/stock/files"
	while read -r _ name; do
		part=${name%.img}
		case $part in
		my_bigball | my_heytap | my_stock) part+=.10010111 ;;
		esac
		unzip -p "$zip" "$part.new.dat.br" </dev/null | brotli -dc |
			python3 scripts/realme_blocks.py "$zip" "$part" "$tmp/parts/$name"
		echo "Restored $name"
	done <"$spec/realme.sha256"
	(cd "$tmp/parts" && sha256sum --strict -c "$spec/realme.sha256")
	while read -r _ name; do
		part=${name%.img}
		if [[ $part != odm ]]; then
			fsck.erofs --extract="$tmp/$part" "$tmp/parts/$name" </dev/null
			awk -v part="$part/" 'index($2, part)==1 {print substr($0,67)}' "$spec/stock-files.sha256" |
				(cd "$tmp" && xargs -r -d '\n' cp --parents --target-directory="$tmp/stock/files" --)
			rm -r -- "${tmp:?}/$part"
		fi
	done <"$spec/realme.sha256"
	mv "$tmp/parts"/{vendor,odm}.img "$tmp/stock/"
else
	(cd "$cache" && sha256sum --strict -c "$spec/stock-kit.sha256")
	mapfile -t parts < <(awk '{print $2}' "$spec/stock-kit.sha256")
	(cd "$cache" && cat -- "${parts[@]}") | zstd -dc | tar --no-same-owner -xf - -C "$tmp/stock"
fi
verify_stock "$tmp/stock"
mv -T -- "$tmp/stock" "$cache/stock"
