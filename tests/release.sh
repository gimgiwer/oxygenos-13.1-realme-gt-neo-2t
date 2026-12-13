#!/usr/bin/env bash
set -euo pipefail

repo=$PWD
tmp=$(mktemp -d)
trap 'rm -rf -- "${tmp:?}"' EXIT
cd "$tmp"
export TMPDIR=$tmp PATH="$tmp:$PATH" GITHUB_REPOSITORY=example/firmware
export TAG=v2026.12.13-alpha.2 GITHUB_EVENT_NAME=push
export GITHUB_REF=refs/tags/$TAG
mkdir .github manifests
ln -s "$repo/scripts" scripts
printf 'sample image' >super.img
sha256sum super.img >manifests/module-fix-super.sha256
git init -q -b main
git config user.name fixture
git config user.email fixture@example.invalid
git config commit.gpgsign false
git config gpg.format ssh
ssh-keygen -q -t ed25519 -N '' -f key
git config user.signingkey "$tmp/key"
printf 'fixture %s\n' "$(cat key.pub)" >.github/release-signers
git commit -qm baseline --allow-empty
git tag --no-sign v2026.12.12-alpha.1
git add manifests
git commit -qm update
git tag -s "$TAG" -m "$TAG"
GITHUB_SHA=$(git rev-parse HEAD)
export GITHUB_SHA
cat >gh <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
"api "*/commits/main*) echo "${MAIN:-$GITHUB_SHA}" ;;
"api "*/git/ref/tags/*) git rev-parse "$TAG" ;;
"api "*/git/tags/*) jq -n --arg sha "$GITHUB_SHA" '{verification:{verified:true},object:{type:"commit",sha:$sha}}' ;;
"api --paginate "*) echo '[{"tag_name":"v2026.12.12-alpha.1","draft":false,"published_at":"2026-12-12"},{"tag_name":"port-inputs","draft":false,"published_at":"2026-12-14"}]' ;;
"api --method POST "*)
	[[ $* == *'## English'* && $* == *'## Русский'* && $* == *'draft=true'* ]]
	echo 123 ;;
"api "*/releases/123)
	jq -n --arg tag "$TAG" --slurpfile assets "$TMPDIR/assets" '{draft:true,prerelease:true,body:"notes",tag_name:$tag,name:$tag,assets:$assets}' ;;
"release upload "*)
	for f in *.part?? SHA256SUMS; do
		digest=$(sha256sum "$f")
		jq -n --arg name "$f" --arg hash "${BAD:-${digest%% *}}" '{name:$name,digest:("sha256:"+$hash),state:"uploaded"}'
	done >"$TMPDIR/assets" ;;
"api --method PATCH "*) touch "$TMPDIR/published" ;;
*) exit 2 ;;
esac
STUB
chmod +x gh
reject() {
	: >assets
	if "$@" scripts/publish_prerelease.sh super.img >log 2>&1 || [[ -e published ]]; then
		echo "Unexpected publication" >&2
		exit 1
	fi
}
reject env MAIN=stale
reject env BAD=broken
grep -q 'sha256:broken' log
reject env TAG=v2026.12.12-alpha.1 GITHUB_REF=refs/tags/v2026.12.12-alpha.1
mv .github/release-signers trusted
touch .github/release-signers
reject env
mv trusted .github/release-signers
: >assets
scripts/publish_prerelease.sh super.img
test -f published
