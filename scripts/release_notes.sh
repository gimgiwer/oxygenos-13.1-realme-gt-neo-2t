#!/usr/bin/env bash
set -euo pipefail

base=$1
target=$2
repo=https://github.com/$GITHUB_REPOSITORY
compare=$repo/compare/$base...$target
git merge-base --is-ancestor "$base" "$target"
read -r digest _ <manifests/module-fix-super.sha256
changes=$(git diff --name-only "$base" "$target")
en=()
ru=()
if [[ $digest == 08ac53d60f06e6789c87b0f42b48f815646eca0069414e38d00faffe6ba06094 && $base == v2026.12.12-alpha.1 ]]; then
	en+=("Removing Hybrid Mount, NeoZygisk or Vector now survives a reboot. Clean installations keep the original defaults.")
	ru+=("Установщик больше не возвращает удалённые Hybrid Mount, NeoZygisk и Vector после перезагрузки. При чистой установке набор модулей прежний.")
elif grep -qxF 'partitions/system_ext/bin/ksu_module_installer.sh' <<<"$changes"; then
	en+=("KernelSU module provisioning changed. [Installer history]($repo/commits/$target/partitions/system_ext/bin/ksu_module_installer.sh)")
	ru+=("Изменилась установка модулей KernelSU. [История установщика]($repo/commits/$target/partitions/system_ext/bin/ksu_module_installer.sh)")
fi
if grep -Eq '^(scripts/|manifests/|\.github/|tests/)' <<<"$changes"; then
	en+=("Build and verification files changed. [Build guide]($repo/blob/$target/BUILD.md#github-actions)")
	ru+=("Обновлены файлы сборки и проверок. [Инструкция]($repo/blob/$target/BUILD.md#github-actions-1)")
fi
en+=("[All changes since $base]($compare)")
ru+=("[Все изменения с $base]($compare)")
cat <<EOF
[English](#english) | [Русский](#русский)

## English

OxygenOS 13.1 for realme GT Neo 2T (RMX3357). This prerelease contains only the super image. QEMU checks the installer. Booting on a phone still requires a separate test.

$(printf -- '- %s\n' "${en[@]}")

Verify the parts with \`sha256sum -c SHA256SUMS\`, then join them in numeric order. Check the resulting SHA-256 below. [Build and device checks]($repo/blob/$target/BUILD.md#english) · [Original firmware]($repo/blob/$target/PROVENANCE.md)

## Русский

OxygenOS 13.1 для realme GT Neo 2T (RMX3357). В предварительный выпуск входит только образ super. QEMU проверяет установщик. Загрузку на телефоне нужно проверить отдельно.

$(printf -- '- %s\n' "${ru[@]}")

Проверьте части командой \`sha256sum -c SHA256SUMS\`, объедините их по порядку номеров и сверьте SHA-256 образа. [Сборка и проверка на устройстве]($repo/blob/$target/BUILD.md#русский) · [Исходные прошивки]($repo/blob/$target/PROVENANCE.md)

\`$digest  super.img\`
EOF
