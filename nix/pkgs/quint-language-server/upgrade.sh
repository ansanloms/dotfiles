#!/usr/bin/env bash
# quint-language-server を指定バージョン（省略時は npm レジストリの最新）へ更新する。
#
# 使い方:
#   nix/pkgs/quint-language-server/upgrade.sh           # 最新へ
#   nix/pkgs/quint-language-server/upgrade.sh 0.21.0     # 指定バージョンへ
set -euo pipefail

PKG="@informalsystems/quint-language-server"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pkg_json_path="$script_dir/package.json"
nix_path="$script_dir/default.nix"

# shellcheck source-path=SCRIPTDIR source=../../lib/upgrade.sh
source "$script_dir/../../lib/upgrade.sh"

version="${1:-$(npm view "$PKG" version)}"
# 範囲指定 (^0.21.0 等) や latest を渡すと nix の version にそのまま書き込まれ実際の版と食い違うため、
# 具体的なバージョン文字列であることを検証する。
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  echo "バージョンの形式が不正: \"${version}\"（期待する形式: 0.20.0 や 1.0.0-rc.3 のような具体的なバージョン文字列）" >&2
  exit 1
fi
echo "対象バージョン: ${version}"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
jq --indent 2 --arg v "$version" --arg p "$PKG" \
  '.version = $v | .dependencies[$p] = $v' "$pkg_json_path" >"$tmp"
cat "$tmp" >"$pkg_json_path"

# nix の npm を使う。
echo "lockfile を再生成中..."
npm install --prefix "$script_dir" --package-lock-only --omit=dev

set_nix_string "$nix_path" version "$version"
