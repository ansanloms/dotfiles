#!/usr/bin/env bash
# Claude Code の skill の取得元 (claude-skills/lock.json) を更新する。
#
# 処理内容:
#   1. 対象の repo を決定 (引数なし: lock のうち pinned でないもの / 引数あり: 指定した repo)
#   2. nix flake prefetch で rev と NAR hash (narHash) を取得
#   3. lock.json へ反映 (キー順・整形は固定。値が変わらなければファイルに触れない)
#
# lock.json は repo の登録簿を兼ねる。`"pinned": true` の repo は引数なしでは上がらない。
# lock に無い repo を登録するときは `"pinned": true` を付けて書く。既にある repo は pinned の有無を保つ。
# 自動で追従させたい repo は、登録後に lock.json から `"pinned": true` を手で消す。
# git add / nix profile upgrade は行わない。完了後に git diff で確認し、手動で反映すること。
#
# 使い方:
#   dot_config/nix/claude-skills/upgrade.sh                        # pinned でない repo を既定ブランチの HEAD へ
#   dot_config/nix/claude-skills/upgrade.sh <owner>/<repo>         # repo を足す (pinned 付き)、または HEAD へ上げる
#   dot_config/nix/claude-skills/upgrade.sh <owner>/<repo> <rev>   # 指定 rev へ (pinned の repo もこの形で上がる)
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lock="$script_dir/lock.json"

# GH_TOKEN があれば nix の GitHub 取得に使う (access-tokens = <host>=<token>)。
# NIX_CONFIG は環境変数で渡すだけで、トークンを出力しない。
if [ -n "${GH_TOKEN:-}" ]; then
  export NIX_CONFIG="${NIX_CONFIG:-}"$'\n'"access-tokens = github.com=${GH_TOKEN}"
fi

if [ ! -f "$lock" ]; then
  printf '{}\n' > "$lock"
fi

# lock.json の全体を整形して標準出力へ (キーを整列、2 スペースインデント、末尾改行)。
normalize() {
  jq -S --indent 2 .
}

# repo を prefetch して lock の該当エントリを更新した JSON を標準出力へ返す。
# pinned の印は既存のエントリから引き継ぐ。lock に無い repo は pinned: true を付けて新規登録する。
update_repo() {
  local json="$1" repo="$2" rev="${3:-}" ref out new_rev hash
  ref="github:${repo}"
  if [ -n "$rev" ]; then
    ref="${ref}/${rev}"
  fi
  echo "${repo}: 取得中..." >&2
  out="$(nix flake prefetch "$ref" --json)"
  new_rev="$(jq -r '.locked.rev' <<<"$out")"
  hash="$(jq -r '.hash' <<<"$out")"
  if [ -z "$new_rev" ] || [ "$new_rev" = "null" ] || [ -z "$hash" ] || [ "$hash" = "null" ]; then
    echo "${repo}: rev または hash を取得できなかった" >&2
    exit 1
  fi
  echo "${repo}: ${new_rev} (${hash})" >&2
  jq --arg repo "$repo" --arg rev "$new_rev" --arg hash "$hash" \
    'if has($repo) then .[$repo] += {rev: $rev, narHash: $hash}
     else .[$repo] = {rev: $rev, narHash: $hash, pinned: true} end' <<<"$json"
}

current="$(cat "$lock")"
updated="$current"

if [ "$#" -eq 0 ]; then
  # pinned でない repo をすべて既定ブランチの HEAD へ。
  mapfile -t repos < <(jq -r 'to_entries[] | select(.value.pinned != true) | .key' <<<"$current")
  for repo in "${repos[@]}"; do
    updated="$(update_repo "$updated" "$repo")"
  done
elif [ "$#" -le 2 ]; then
  repo="$1"
  if ! [[ "$repo" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]]; then
    echo "repo は <owner>/<repo> の形で指定する: ${repo}" >&2
    exit 1
  fi
  is_new=false
  if [ "$(jq --arg repo "$repo" 'has($repo)' <<<"$current")" = "false" ]; then
    is_new=true
  fi
  updated="$(update_repo "$updated" "$repo" "${2:-}")"
else
  echo "使い方: $0 [<owner>/<repo> [<rev>]]" >&2
  exit 1
fi

# 値が変わらなければ書き換えない。書き込みは一時ファイル経由で、途中で失敗しても lock を壊さない。
new_text="$(normalize <<<"$updated")"
if [ "$new_text" != "$(normalize <<<"$current")" ] || [ "$new_text" != "$(cat "$lock")" ]; then
  tmp="$(mktemp "${lock}.XXXXXX")"
  trap 'rm -f -- "$tmp"' EXIT
  printf '%s\n' "$new_text" > "$tmp"
  mv -f -- "$tmp" "$lock"
  trap - EXIT
fi

# 新規登録の知らせは、lock の書き込みが終わってから出す。
if [ "${is_new:-false}" = true ]; then
  echo "${repo} を \"pinned\": true 付きで登録した。引数なしの upgrade.sh では上がらない。" >&2
  echo "自動で追従させるなら、lock.json から \"pinned\": true を手で消すこと。" >&2
fi

echo
echo "更新完了。git diff で確認し、問題なければ反映:"
echo "  git add dot_config/nix/claude-skills/lock.json"
echo "  chezmoi apply"
echo "  nix profile upgrade --all --impure"
echo "  claude-skills-sync"
