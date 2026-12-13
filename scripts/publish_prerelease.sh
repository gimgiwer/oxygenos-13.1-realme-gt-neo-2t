#!/usr/bin/env bash
set -euo pipefail

[[ ${GITHUB_EVENT_NAME:-} == workflow_dispatch && ${GITHUB_REF:-} == refs/heads/main ]] || exit 1
[[ $TAG =~ ^v[0-9]{4}\.[0-9]{2}\.[0-9]{2}-(alpha|beta|rc)\.[0-9]+$ ]] || exit 1
[[ $# == 1 && -f $1 ]] || exit 1
api="repos/$GITHUB_REPOSITORY"
image=$(realpath -e -- "$1")
read -r expected _ <manifests/module-fix-super.sha256
printf '%s  %s\n' "$expected" "$image" | sha256sum --strict -c -

check_refs() {
	[[ $(gh api "$api/commits/main" --jq .sha) == "$GITHUB_SHA" ]] || return 1
	[[ $(gh api "$api/commits/$TAG" --jq .sha) == "$GITHUB_SHA" ]] || return 1
}

check_refs
id=$(gh release view "$TAG" -R "$GITHUB_REPOSITORY" --json databaseId --jq .databaseId)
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
draft | jq -er '.assets[] | select(.state == "uploaded") | [.name,.digest] | @tsv' | sort >remote.tsv
sha256sum -- "${files[@]}" SHA256SUMS | awk '{print $2 "\tsha256:" $1}' | sort >local.tsv
diff -u local.tsv remote.tsv
check_refs
gh api --method PATCH "$release" -F draft=false -F prerelease=true --jq .html_url
