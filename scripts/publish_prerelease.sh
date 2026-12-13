#!/usr/bin/env bash
set -euo pipefail

scripts/check_release_tag.sh
repo=$PWD
[[ $# == 1 && -f $1 ]] || exit 1
api="repos/$GITHUB_REPOSITORY"
image=$(realpath -e -- "$1")
read -r expected _ <manifests/module-fix-super.sha256
printf '%s  %s\n' "$expected" "$image" | sha256sum --strict -c -

releases=$(gh api --paginate "$api/releases?per_page=100" | jq -s 'add')
id=$(jq -r --arg tag "$TAG" '.[] | select(.tag_name == $tag) | .id' <<<"$releases")
if [[ -z $id ]]; then
	base=$(jq -er '[.[] | select(.draft == false and (.tag_name | startswith("v")))] | max_by(.published_at).tag_name' <<<"$releases")
	notes=$(scripts/release_notes.sh "$base" "$TAG")
	id=$(gh api --method POST "$api/releases" -f tag_name="$TAG" -f name="$TAG" \
		-f target_commitish="$GITHUB_SHA" -f body="$notes" -F draft=true -F prerelease=true --jq .id)
fi
[[ $id =~ ^[0-9]+$ ]]
release=$api/releases/$id
draft() {
	gh api "$release" | jq -e --arg tag "$TAG" '
		select(.draft and .prerelease and .tag_name == $tag and .name == $tag and (.body | length > 0))'
}

draft | jq -e '.assets == []'
parts=$(mktemp -d)
prefix="RMX3357-OxygenOS-13.1-${TAG#v}-super.img.part"
split -b 1879048192 --numeric-suffixes=1 -a 2 "$image" "$parts/$prefix"
cd "$parts"
files=("$prefix"??)
sha256sum -- "${files[@]}" >SHA256SUMS
gh release upload "$TAG" -R "$GITHUB_REPOSITORY" "${files[@]}" SHA256SUMS
draft | jq -er 'select(.assets | all(.state == "uploaded")) | .assets[] | [.name,.digest] | @tsv' | sort >remote.tsv
sha256sum -- "${files[@]}" SHA256SUMS | awk '{print $2 "\tsha256:" $1}' | sort >local.tsv
diff -u local.tsv remote.tsv
cd "$repo"
scripts/check_release_tag.sh
gh api --method PATCH "$release" -F draft=false -F prerelease=true --jq .html_url
