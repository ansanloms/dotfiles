#!/usr/bin/env bash
# kotlin-lsp を指定バージョン（省略時は GitHub の最新リリース）へ更新する。
#
# tar.gz 本体（約 375 MB）は落とさない。
#
# 使い方:
#   dot_config/nix/kotlin-lsp/upgrade.sh             # 最新へ
#   dot_config/nix/kotlin-lsp/upgrade.sh 271.3588.0  # 指定バージョンへ
set -euo pipefail

REPO="Kotlin/kotlin-lsp"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/../kotlin-lsp.nix"

# nix の system -> 配布物のファイル名の接尾辞（kotlin-lsp.nix の suffixes と同じ）。
declare -A SUFFIXES=(
  ["x86_64-linux"]=""
  ["aarch64-linux"]="-aarch64"
)

# nix ファイル内の最初の `<key> = "...";` の値を置換する。
# value は sed の置換文字列に埋め込むため、`/` `&` `\` をエスケープする。
set_nix_string() {
  local file="$1" key="$2" raw="$3" value
  value="$(printf '%s' "$raw" | sed -e 's/[\/&\\]/\\&/g')"
  if ! grep -qE "\b${key} = \"[^\"]*\";" "$file"; then
    echo "${file} に ${key} の定義が見つからない" >&2
    exit 1
  fi
  sed -i -E "0,/(\b${key} = \")[^\"]*(\";)/s//\1${value}\2/" "$file"
  if ! grep -qF "${key} = \"${raw}\";" "$file"; then
    echo "${file} の ${key} を更新できなかった" >&2
    exit 1
  fi
}

# nix ファイル内の `"<system>" = "sha256-...";` の hash を置換する。
# suffixes 側の `"<system>" = "..."` に当たらないよう sha256- を前提にする。
set_nix_system_hash() {
  local file="$1" system="$2" raw="$3" value
  value="$(printf '%s' "$raw" | sed -e 's/[\/&\\]/\\&/g')"
  if ! grep -qE "\"${system}\" = \"sha256-[^\"]*\"" "$file"; then
    echo "${file} に ${system} の hash 定義が見つからない" >&2
    exit 1
  fi
  sed -i -E "0,/(\"${system}\" = \")sha256-[^\"]*(\")/s//\1${value}\2/" "$file"
  if ! grep -qF "\"${system}\" = \"${raw}\"" "$file"; then
    echo "${file} の ${system} の hash を更新できなかった" >&2
    exit 1
  fi
}

if [ -n "${1:-}" ]; then
  version="$1"
else
  tag="$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)"
  version="${tag#kotlin-lsp/v}"
fi
if [ -z "$version" ] || [[ "$version" == */* ]]; then
  echo "バージョンを決定できなかった: ${version}" >&2
  exit 1
fi
echo "対象バージョン: ${version}"

# .sha256 の形式は `<hex> *<filename>`。
declare -A hashes=()
for system in "${!SUFFIXES[@]}"; do
  file="kotlin-server-${version}${SUFFIXES[$system]}.tar.gz"
  echo "${system}: hash を取得中..."
  hex="$(curl -fsSL "https://download.jetbrains.com/language-server/kotlin-server/${version}/${file}.sha256" | awk '{print $1}')"
  if ! [[ "$hex" =~ ^[0-9a-f]{64}$ ]]; then
    echo "${system}: sha256 を取得できなかった: ${hex}" >&2
    exit 1
  fi
  hashes[$system]="$(nix hash convert --hash-algo sha256 --to sri "$hex")"
  echo "${system}: ${hashes[$system]}"
done

set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done
