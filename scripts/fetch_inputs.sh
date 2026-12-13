#!/usr/bin/env bash
set -euo pipefail

cache=$(realpath -m -- "${1:?Specify a cache directory}")
mkdir -p "$cache"
if [[ -n ${REALME_OTA:-} ]]; then
	REALME_OTA=$(realpath -e -- "$REALME_OTA")
fi
case ${STOCK_SOURCE:-auto} in
auto | kit | ota) ;;
*)
	echo "Expected STOCK_SOURCE=auto, kit or ota" >&2
	exit 2
	;;
esac
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
spec=$PWD/manifests/ota
repo=$PWD
base=$(jq -r .inputs "$spec/sources.json")
cd "$cache"
fetch() {
	local hash=$1 name=$2 url
	shift 2
	[[ $name != */* ]] || exit 1
	if [[ -f $name ]] && printf '%s  %s\n' "$hash" "$name" | sha256sum --strict -c -; then
		return
	fi
	[[ ! -e $name && ! -L $name ]] || {
		echo "Invalid cached input $name" >&2
		exit 1
	}
	local tmp
	tmp=$(mktemp -- "./$name.XXXXXXXX")
	for url in "$@"; do
		if curl --fail --location --silent --show-error --proto '=https' --retry 2 \
			--connect-timeout 25 --max-time 1800 -o "$tmp" "$url" &&
			printf '%s  %s\n' "$hash" "$tmp" | sha256sum --strict -c -; then
			mv -- "$tmp" "$name"
			return
		fi
	done
	rm -f -- "$tmp"
	echo "No verified download for $name" >&2
	exit 1
}

read -r hash name <"$spec/oneplus-zip.sha256"
mapfile -t urls < <(jq -r '.oneplus[]' "$spec/sources.json")
fetch "$hash" "$name" "${urls[@]}"
while read -r hash name; do
	fetch "$hash" "$name" "$base/$name" </dev/null
done <"$spec/port-inputs.sha256"

if [[ -d stock ]]; then
	"$repo/scripts/prepare_stock.sh" "$cache"
	exit 0
fi
if [[ -n ${REALME_OTA:-} ]]; then
	"$repo/scripts/prepare_stock.sh" "$cache" "$REALME_OTA"
	exit 0
fi
if [[ ${STOCK_SOURCE:-auto} != kit ]]; then
	url=$(jq -r .realme "$spec/sources.json")
	tmp=$(mktemp -d "$cache/.download.XXXXXXXX")
	trap 'rm -rf -- "${tmp:?}"' EXIT
	if timeout 1200 aria2c --max-tries=3 --timeout=45 --connect-timeout=20 -s 6 -x 6 \
		--file-allocation=none --show-console-readout=false --summary-interval=60 \
		-d "$tmp" -o realme.zip "$url"; then
		"$repo/scripts/prepare_stock.sh" "$cache" "$tmp/realme.zip"
		exit 0
	fi
	[[ ${STOCK_SOURCE:-auto} == auto ]] || exit 1
	echo "Realme CDN unavailable. Using the verified RMX3357 subset." >&2
fi
while read -r hash name; do
	fetch "$hash" "$name" "$base/$name" </dev/null
done <"$spec/stock-kit.sha256"
"$repo/scripts/prepare_stock.sh" "$cache"
