#!/usr/bin/env bash
# gwscli を上流の現行バイナリへ更新する。
#
# 上流は同じ URL を上書きして配り、版付き URL が無い。そのため引数でのバージョン指定はできない。
#
# 使い方:
#   dot_config/nix/gwscli/upgrade.sh
set -euo pipefail

BASE_URL="https://dl.google.com/workspace-cli"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/../gwscli.nix"

# nix の system -> 配布物の platform（gwscli.nix の targets と同じ）。
declare -A TARGETS=(
  ["x86_64-linux"]="linux"
  ["aarch64-linux"]="linux_arm64"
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
# targets 側の `"<system>" = "..."` に当たらないよう sha256- を前提にする。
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
