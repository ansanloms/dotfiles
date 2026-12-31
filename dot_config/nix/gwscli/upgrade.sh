#!/usr/bin/env bash
# gwscli を上流の現行バイナリへ更新する。
#
# 処理内容:
#   1. platform ごとの配布 ELF の hash を nix store prefetch-file で取得
#   2. gwscli.nix の現在値とすべて同じなら「更新なし」で終了 (ファイルは書き換えない)
#   3. 違えば x86_64 バイナリの Last-Modified から version (0-unstable-YYYY-MM-DD) を作る
#   4. gwscli.nix の version / system 別 hash を反映
#
# 上流は同じ URL を上書きして配り、版付き URL が無い。そのため引数でのバージョン指定はできない。
#
# git add / home-manager switch は行わない。完了後に git diff で確認し、手動で反映すること。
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
# value は sed の置換文字列に埋め込むため、`/` `&` `\` をエスケープする
# （SRI hash の base64 は `/` を含みうる）。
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
# value は set_nix_string と同じく `/` `&` `\` をエスケープして sed の置換側へ埋め込む。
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

# 1. platform ごとの hash を取得（SRI sha256- 形式でそのまま nix へ書ける）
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

# 2. 現在値と同じなら何もしない
if [ "$changed" -eq 0 ]; then
  echo "更新なし"
  exit 0
fi

# 3. x86_64 バイナリの Last-Modified から version を作る
last_modified="$(curl -fsSI "${BASE_URL}/${TARGETS[x86_64-linux]}/gwscli" |
  tr -d '\r' | sed -n -E 's/^[Ll][Aa][Ss][Tt]-[Mm][Oo][Dd][Ii][Ff][Ii][Ee][Dd]:[[:space:]]*//p' | head -n 1)"
if [ -z "$last_modified" ]; then
  echo "Last-Modified ヘッダを取得できなかった" >&2
  exit 1
fi
version="0-unstable-$(date -u -d "$last_modified" +%Y-%m-%d)"
echo "対象バージョン: ${version}"

# 4. gwscli.nix へ反映
set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done

echo
echo "更新完了。git diff で確認し、問題なければ反映:"
echo "  git add dot_config/nix/gwscli.nix"
echo "  chezmoi apply"
echo "  home-manager switch --flake ~/.config/nix#\$USER --impure"
