#!/usr/bin/env bash
# gwscli を上流の現行バイナリへ更新する。
#
# 上流は同じ URL を上書きして配り、版付き URL が無い。そのため引数でのバージョン指定はできない。
#
# 使い方:
#   nix/pkgs/gwscli/upgrade.sh
set -euo pipefail

BASE_URL="https://dl.google.com/workspace-cli"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/default.nix"

# shellcheck source-path=SCRIPTDIR source=../../lib/upgrade.sh
source "$script_dir/../../lib/upgrade.sh"

# nix の system -> 配布物の platform（default.nix の targets と同じ）。
declare -A TARGETS=(
  ["x86_64-linux"]="linux"
  ["aarch64-linux"]="linux_arm64"
)

declare -A hashes=()
changed=0
for system in "${!TARGETS[@]}"; do
  target="${TARGETS[$system]}"
  echo "${system}: hash を取得中..."
  hashes[$system]="$(nix store prefetch-file --json "${BASE_URL}/${target}/gwscli" | jq -r .hash)"
  echo "${system}: ${hashes[$system]}"
  if ! grep -qF "\"${system}\" = \"${hashes[$system]}\"" "$nix_path"; then
    changed=1
  fi
done

if [ "$changed" -eq 0 ]; then
  echo "更新なし"
  exit 0
fi

last_modified="$(curl -fsSI "${BASE_URL}/${TARGETS[x86_64-linux]}/gwscli" |
  tr -d '\r' | sed -n -E 's/^[Ll][Aa][Ss][Tt]-[Mm][Oo][Dd][Ii][Ff][Ii][Ee][Dd]:[[:space:]]*//p' | head -n 1)"
if [ -z "$last_modified" ]; then
  echo "Last-Modified ヘッダを取得できなかった" >&2
  exit 1
fi
version="0-unstable-$(date -u -d "$last_modified" +%Y-%m-%d)"
echo "対象バージョン: ${version}"

set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done
