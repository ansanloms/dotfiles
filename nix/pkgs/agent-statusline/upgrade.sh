#!/usr/bin/env bash
# agent-statusline を指定バージョン（省略時は GitHub の最新リリース）へ更新する。
#
# 使い方:
#   nix/pkgs/agent-statusline/upgrade.sh          # 最新へ
#   nix/pkgs/agent-statusline/upgrade.sh 0.2.0    # 指定バージョンへ
set -euo pipefail

REPO="ansanloms/agent-statusline"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/default.nix"

# shellcheck source-path=SCRIPTDIR source=../../lib/upgrade.sh
source "$script_dir/../../lib/upgrade.sh"

# nix の system -> Release 資産の target（default.nix の targets と同じ）。
declare -A TARGETS=(
  ["x86_64-linux"]="linux-x64"
  ["aarch64-linux"]="linux-arm64"
)

# タグ = version
version="${1:-$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)}"
echo "対象バージョン: ${version}"

declare -A hashes=()
for system in "${!TARGETS[@]}"; do
  target="${TARGETS[$system]}"
  echo "${system}: hash を取得中..."
  hashes[$system]="$(nix store prefetch-file --json \
    "https://github.com/${REPO}/releases/download/${version}/agent-statusline-${target}" | jq -r .hash)"
  echo "${system}: ${hashes[$system]}"
done

set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done
