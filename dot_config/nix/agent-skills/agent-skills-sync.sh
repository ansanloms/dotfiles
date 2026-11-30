# profile (~/.nix-profile/share/agent-skills) から ~/.claude/skills へ skill を同期する。
# 環境変数: AGENT_SKILLS_SRC (同期元)、CLAUDE_CONFIG_DIR (配置先の親)。
# shebang と errexit nounset pipefail は writeShellApplication が付ける。

src_root="${AGENT_SKILLS_SRC:-$HOME/.nix-profile/share/agent-skills}"
dest="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"

# 同期元が無い状態で掃除が走ると、配置済みの skill を全部消してしまう。何も変えずに止める。
if [ ! -d "$src_root" ]; then
  echo "エラー: 同期元が無い: $src_root (nix profile upgrade --all --impure を先に実行する)" >&2
  exit 1
fi

mkdir -p -- "$dest"

# 同期元の各 skill は store への symlink になりうる。末尾 / を付けて中身を同期する。
# --checksum: store のファイルは mtime が固定で、サイズと mtime の比較では同サイズの変更を取りこぼす。
# --chmod=u+w: store の読み取り専用 mode を引き継ぐと、辞書キャッシュなどを書けない。
# --filter=':- .gitignore': skill が .gitignore に挙げたもの (実行時に作る node_modules やキャッシュ) は、同期で消さず上書きもしない。
# --delete-after (--delete を含意): 削除の判定は配置先の .gitignore を読む。転送を終えて新しい .gitignore を置いてから削除し、配置先に無い・古い場合でも同期元の .gitignore で判定させる。
for src in "$src_root"/*/; do
  [ -d "$src" ] || continue
  name="$(basename -- "$src")"
  if [ -L "$dest/$name" ]; then
    echo "警告: $dest/$name は symlink のため同期しない" >&2
    continue
  fi
  rsync -a --checksum --delete-after --chmod=u+w --filter=':- .gitignore' -- "$src" "$dest/$name/"
done

# 同期元に無くなった skill の掃除。配置先の直下のディレクトリ (symlink は辿らない) のうち、
# .nix-managed を持つものだけが対象。印の無いディレクトリには触れない。
while IFS= read -r -d "" dir; do
  name="$(basename -- "$dir")"
  if [ -f "$dir/.nix-managed" ] && [ ! -e "$src_root/$name" ]; then
    rm -rf -- "${dest:?}/${name:?}"
  fi
done < <(find "$dest" -mindepth 1 -maxdepth 1 -type d -print0)
