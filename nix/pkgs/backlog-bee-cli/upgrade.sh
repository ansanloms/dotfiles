#!/usr/bin/env bash
# backlog-bee-cli を指定バージョン（省略時は npm レジストリの最新）へ更新する。
#
# 使い方:
#   nix/pkgs/backlog-bee-cli/upgrade.sh           # 最新へ
#   nix/pkgs/backlog-bee-cli/upgrade.sh 1.1.0     # 指定バージョンへ
set -euo pipefail

PKG="@nulab/bee"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pkg_json_path="$script_dir/package.json"
nix_path="$script_dir/default.nix"

# shellcheck source-path=SCRIPTDIR source=../../lib/upgrade.sh
source "$script_dir/../../lib/upgrade.sh"

version="${1:-$(npm view "$PKG" version)}"
# 範囲指定 (^1.1.0 等) や latest を渡すと nix の version にそのまま書き込まれ bee --version と食い違うため、
# 具体的なバージョン文字列であることを検証する。
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  echo "バージョンの形式が不正: \"${version}\"（期待する形式: 1.1.1 や 1.0.0-rc.3 のような具体的なバージョン文字列）" >&2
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
