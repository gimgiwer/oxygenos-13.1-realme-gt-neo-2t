#!/usr/bin/env bash
set -euo pipefail

[[ $TAG =~ ^v[0-9]{4}\.[0-9]{2}\.[0-9]{2}-(alpha|beta|rc)\.[0-9]+$ ]] || exit 1
case "$GITHUB_EVENT_NAME:$GITHUB_REF" in
"push:refs/tags/$TAG" | workflow_dispatch:refs/heads/main) ;;
*) exit 1 ;;
esac

api="repos/$GITHUB_REPOSITORY"
ref=refs/tags/$TAG
object=$(git rev-parse --verify "$ref^{tag}")
git -c gpg.ssh.allowedSignersFile="$PWD/.github/release-signers" verify-tag "$object"
[[ $(git cat-file tag "$object" | sed -n '3p') == "tag $TAG" ]]
[[ $(git rev-parse "$ref^{commit}") == "$GITHUB_SHA" ]]
[[ $(gh api "$api/commits/main" --jq .sha) == "$GITHUB_SHA" ]]
[[ $(gh api "$api/git/ref/tags/$TAG" --jq .object.sha) == "$object" ]]
gh api "$api/git/tags/$object" | jq -e --arg sha "$GITHUB_SHA" '
  .verification.verified and .object.type == "commit" and .object.sha == $sha' >/dev/null
