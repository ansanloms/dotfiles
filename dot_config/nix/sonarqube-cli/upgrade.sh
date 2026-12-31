#!/usr/bin/env bash
# sonarqube-cli を指定バージョン（省略時は GitHub の最新リリース）へ更新する。
#
# 使い方:
#   dot_config/nix/sonarqube-cli/upgrade.sh                # 最新へ
#   dot_config/nix/sonarqube-cli/upgrade.sh 1.1.0.3122     # 指定バージョンへ
set -euo pipefail

REPO="SonarSource/sonarqube-cli"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_path="$script_dir/../sonarqube-cli.nix"

# nix の system -> 配布物の target（sonarqube-cli.nix の targets と同じ）。
declare -A TARGETS=(
  ["x86_64-linux"]="linux-x86-64"
  ["aarch64-linux"]="linux-arm64"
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

version="${1:-$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)}"
echo "対象バージョン: ${version}"

declare -A hashes=()
for system in "${!TARGETS[@]}"; do
  target="${TARGETS[$system]}"
  echo "${system}: hash を取得中..."
  hashes[$system]="$(nix store prefetch-file --json \
    "https://binaries.sonarsource.com/Distribution/sonarqube-cli/${version}/linux/sonarqube-cli-${version}-${target}.bin" | jq -r .hash)"
  echo "${system}: ${hashes[$system]}"
done

set_nix_string "$nix_path" version "$version"
for system in "${!hashes[@]}"; do
  set_nix_system_hash "$nix_path" "$system" "${hashes[$system]}"
done
