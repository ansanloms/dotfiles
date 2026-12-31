#!/usr/bin/env bash
# md2html を指定バージョン（省略時は GitHub の最新リリース）へ更新する。
#
# 使い方:
#   nix/pkgs/md2html/upgrade.sh          # 最新へ
#   nix/pkgs/md2html/upgrade.sh 0.2.1    # 指定バージョンへ（先頭の v は省略可）
set -euo pipefail

REPO="ansanloms/md2html"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/default.nix"

# shellcheck source-path=SCRIPTDIR source=../../lib/upgrade.sh
source "$script_dir/../../lib/upgrade.sh"

# nix の system -> Release 資産の target（default.nix の targets と同じ）。
# SHA256SUMS には darwin も載るが、nix に無い system は更新しない。
declare -A TARGETS=(
  ["x86_64-linux"]="bun-linux-x64"
  ["aarch64-linux"]="bun-linux-arm64"
)

# タグは v プレフィックス無し。引数に誤って "v" を付けた場合に備えて除去する。
if [[ $# -ge 1 ]]; then
  version="${1#v}"
else
  version="$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)"
fi
echo "対象バージョン: ${version}"

# sha256sum 形式: `<hex>  <name>` (name の前に `*` が付く場合もある)
echo "SHA256SUMS を取得中..."
sums="$(gh release download "$version" --repo "$REPO" --pattern SHA256SUMS -O -)"

declare -A hashes=()
for system in "${!TARGETS[@]}"; do
  target="${TARGETS[$system]}"
  hex="$(awk -v name="md2html-${target}" '
    { n = $2; sub(/^\*/, "", n) }
    length($1) == 64 && $1 ~ /^[0-9a-f]+$/ && n == name { print $1; exit }
  ' <<<"$sums")"
  if [[ -z "$hex" ]]; then
    echo "SHA256SUMS に md2html-${target} が見つからない" >&2
    exit 1
  fi
  hashes[$system]="$(nix hash convert --hash-algo sha256 --to sri "$hex")"
  echo "${system}: ${hashes[$system]}"
done

set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done
