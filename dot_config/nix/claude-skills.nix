# Claude Code の skill を 1 件ずつ derivation にし、~/.claude/skills へ同期する。
# 入れる skill は packages.nix に `(claude-skill "<owner>/<repo>" "<path>")` で 1 行ずつ書く。
# 取得元の rev と narHash は claude-skills/lock.json に持ち、claude-skills/upgrade.sh で更新する。
#
# 2 つを出す。
# - claude-skill: repo と path から skill 1 件の derivation を返す関数。出力は $out/share/claude-skills/<name>/。
# - claude-skills-sync: profile (~/.nix-profile/share/claude-skills) から ~/.claude/skills へ同期するプログラム。
#
# store への symlink にしないのは、ja-tech-proofread が scripts/.cache/ へ辞書キャッシュを書くため。
# 同期は skill 単位のコピーで行い、`.nix-managed` を持つディレクトリだけを管理対象として扱う。
{
  lib,
  runCommand,
  writeShellApplication,
  rsync,
  coreutils,
  findutils,
  importNpmLock,
  nodejs_26,
}:

let
  lock = builtins.fromJSON (builtins.readFile ./claude-skills/lock.json);

  # lock の `<owner>/<repo>` から取得元を引く。lock に無ければ upgrade.sh での登録を促して失敗する。
  fetchRepo =
    repo:
    let
      parts = lib.splitString "/" repo;
      entry =
        lock.${repo}
          or (throw "claude-skills: ${repo} が lock に無い。dot_config/nix/claude-skills/upgrade.sh ${repo} を実行して登録する");
    in
    builtins.fetchTree {
      type = "github";
      owner = builtins.elemAt parts 0;
      repo = builtins.elemAt parts 1;
      inherit (entry) rev narHash;
    };

  # 実行時依存 (node_modules) を要する skill の判定。次の条件で判定する:
  # 取り出し元に scripts/package-lock.json があり、scripts/package.json の dependencies が空でない。
  # devDependencies だけの skill は対象外。判定は評価時に行う。
  needsNodeModules =
    src:
    builtins.pathExists "${src}/scripts/package-lock.json"
    && builtins.pathExists "${src}/scripts/package.json"
    && (builtins.fromJSON (builtins.readFile "${src}/scripts/package.json")).dependencies or { } != { };

  # skill 1 件の derivation。取り出し元に SKILL.md が無ければ失敗する (上流の改名・削除を build gate で止める)。
  # skill 名は path の basename。別 repo の同名 skill は buildEnv で衝突して失敗する。
  claude-skill =
    repo: path:
    let
      name = baseNameOf path;
      src = "${fetchRepo repo}/${path}";

      # 該当 skill の node_modules。textlint などを `npx --no --prefix` で呼ぶため実体が要る。
      # importNpmLock は package-lock.json の resolved / integrity から依存を取得する (npmDepsHash 不要)。
      # devDependencies は入れない。
      nodeModules = importNpmLock.buildNodeModules {
        npmRoot = "${src}/scripts";
        nodejs = nodejs_26;
        derivationArgs = {
          npmInstallFlags = "--omit=dev";
        };
      };
    in
    runCommand "claude-skill-${name}" { } ''
      if [ ! -f ${src}/SKILL.md ]; then
        echo "SKILL.md が無い: ${name} (${repo}: ${path})" >&2
        exit 1
      fi
      mkdir -p $out/share/claude-skills
      cp -a ${src} $out/share/claude-skills/${name}
      chmod -R u+w $out/share/claude-skills/${name}
      : > $out/share/claude-skills/${name}/.nix-managed

      ${lib.optionalString (needsNodeModules src) ''
        # node_modules は実体でコピーする。.bin の相対 symlink は cp -a で保たれる。
        cp -a ${nodeModules}/node_modules $out/share/claude-skills/${name}/scripts/node_modules
        chmod -R u+w $out/share/claude-skills/${name}/scripts/node_modules
        # npm の管理ファイルで実行時に読まれず、store パスの参照が残るため出力へ持ち込まない。
        rm -f $out/share/claude-skills/${name}/scripts/node_modules/.package-lock.json

        # patchShebangs が書いた store のインタプリタ (node・bash など) を指す shebang を env に戻す。
        # 配置先 (~/.claude/skills) のコピーは、profile を上げてから次に claude-skills-sync を実行するまで古い store パスを指したままになる。
        # その間に GC されると実行できなくなるため戻す。戻した結果、スクリプトは PATH の先頭のインタプリタで動く (`npx --prefix` で呼ぶ運用と同じ)。
        # 対象は実体ファイルだけ (symlink は辿らない)。
        # 引数つきは `env -S` で渡す。`/nix/store/<hash-name>/bin/<interp>` の形に当てはまらないものはビルドを止めて知らせる。
        shebang_re='^#!/nix/store/[^/[:space:]]+/bin/([^/[:space:]]+)([[:space:]]+(.*))?$'
        find $out/share/claude-skills/${name} -path '*/scripts/node_modules/*' -type f -print0 |
          while IFS= read -r -d "" f; do
            if [ "$(head -c 12 "$f" | tr -d '\0')" = "#!/nix/store" ]; then
              line="$(head -n 1 "$f")"
              if [[ "$line" =~ $shebang_re ]]; then
                interp="''${BASH_REMATCH[1]}"
                args="''${BASH_REMATCH[3]}"
                if [ -n "$args" ]; then
                  new="#!/usr/bin/env -S $interp $args"
                else
                  new="#!/usr/bin/env $interp"
                fi
                tmp="$(mktemp)"
                { printf '%s\n' "$new"; tail -n +2 "$f"; } > "$tmp"
                cat "$tmp" > "$f"
                rm -f "$tmp"
              else
                echo "想定外の store shebang: $f: $line" >&2
                exit 1
              fi
            fi
          done
      ''}
    '';

  claude-skills-sync = writeShellApplication {
    name = "claude-skills-sync";
    runtimeInputs = [
      rsync
      coreutils
      findutils
    ];
    text = ''
      src_root="''${CLAUDE_SKILLS_SRC:-$HOME/.nix-profile/share/claude-skills}"
      dest="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"

      # 同期元が無い状態で掃除が走ると、配置済みの skill を全部消してしまう。何も変えずに止める。
      if [ ! -d "$src_root" ]; then
        echo "エラー: 同期元が無い: $src_root (nix profile upgrade --all --impure を先に実行する)" >&2
        exit 1
      fi

      mkdir -p -- "$dest"

      # 同期元の各 skill は store への symlink になりうる。末尾 / を付けて中身を同期する。
      # --checksum: store のファイルは mtime が固定で、サイズと mtime の比較では同サイズの変更を取りこぼす。
      # --chmod=u+w: store の読み取り専用 mode を引き継ぐと、辞書キャッシュを書けない。
      # --exclude=/scripts/.cache/: 実行時に作られる辞書キャッシュを同期で消さない。
      for src in "$src_root"/*/; do
        [ -d "$src" ] || continue
        name="$(basename -- "$src")"
        if [ -L "$dest/$name" ]; then
          echo "警告: $dest/$name は symlink のため同期しない" >&2
          continue
        fi
        rsync -a --checksum --delete --chmod=u+w --exclude=/scripts/.cache/ -- "$src" "$dest/$name/"
      done

      # 同期元に無くなった skill の掃除。配置先の直下のディレクトリ (symlink は辿らない) のうち、
      # .nix-managed を持つものだけが対象。印の無いディレクトリには触れない。
      while IFS= read -r -d "" dir; do
        name="$(basename -- "$dir")"
        if [ -f "$dir/.nix-managed" ] && [ ! -e "$src_root/$name" ]; then
          rm -rf -- "''${dest:?}/''${name:?}"
        fi
      done < <(find "$dest" -mindepth 1 -maxdepth 1 -type d -print0)
    '';
  };
in
{
  inherit claude-skill claude-skills-sync;
}
