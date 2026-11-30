# Claude Code の skill を 1 件ずつ derivation にし、~/.claude/skills へ同期する。
# 入れる skill は packages.nix に `(agent-skill "<input 名>" "<path>")` で 1 行ずつ書く。
# 取得元は agent-skills/flake.nix の input で、rev と narHash はメインの flake.lock が持つ。
#
# 2 つを出す。
# - agent-skill: sub-flake の input 名と path から skill 1 件の derivation を返す関数。出力は $out/share/agent-skills/<name>/。
# - agent-skills-sync: profile (~/.nix-profile/share/agent-skills) から ~/.claude/skills へ同期するプログラム。
#
# store への symlink にしないのは、ja-tech-proofread が scripts/.cache/ へ辞書キャッシュを書くため。
# 同期は skill 単位のコピーで行い、`.nix-managed` を持つディレクトリだけを管理対象として扱う。
{
  lib,
  sources,
  runCommand,
  writeShellApplication,
  rsync,
  coreutils,
  findutils,
  importNpmLock,
  nodejs_26,
}:

let
  # agent-skills/flake.nix の input の宣言。URL に書いた rev と固定された rev の突き合わせに使う。
  declared = (import ./agent-skills/flake.nix).inputs;

  # URL に 40 桁の rev を書いた github input について、flake.lock に固定された rev と一致するかを確かめる。
  # rev を書き換えて nix flake update を実行し忘れると、flake.lock が古い rev のままになるため評価を失敗させる。
  # 検査は fetchSource を通る input (packages.nix が使っている input) にだけ走る。
  # rev の無い URL (ブランチ追従)・?rev= や ?dir= を付けた URL・github 以外・url を持たない書き方は検査しない。sources に無い input も扱わない。
  checkRev =
    input:
    let
      url = declared.${input}.url or null;
      m =
        if builtins.isString url then builtins.match "github:[^/]+/[^/]+/([0-9a-fA-F]{40})" url else null;
    in
    if m != null && sources ? ${input} && sources.${input}.rev != builtins.head m then
      throw "agent-skills: ${input} の rev が食い違う (URL: ${builtins.head m}、固定: ${sources.${input}.rev})。nix flake update --flake path:dot_config/nix agent-skills を実行する"
    else
      true;

  # sub-flake (agent-skills/flake.nix) の input 名から取得元を引く。無ければ input の追加を促して失敗する。
  fetchSource =
    input:
    builtins.seq (checkRev input) (
      sources.${input}
        or (throw "agent-skills: ${input} が sub-flake の input に無い (使えるもの: ${lib.concatStringsSep ", " (builtins.attrNames sources)})。dot_config/nix/agent-skills/flake.nix の input に足し、nix flake update --flake path:dot_config/nix agent-skills を実行する")
    );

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
  agent-skill =
    input: path:
    let
      name = baseNameOf path;
      src = "${fetchSource input}/${path}";

      # 該当 skill の node_modules。textlint などを `npx --no --prefix` で呼ぶため実体が要る。
      # importNpmLock は package-lock.json の resolved / integrity から依存を取得する (npmDepsHash 不要)。
      # devDependencies は入れない。
      nodeModules = importNpmLock.buildNodeModules {
        npmRoot = "${src}/scripts";
        nodejs = nodejs_26;
        derivationArgs = {
          npmInstallFlags = "--omit=dev";
          # 上流の skill は scripts/.npmrc で install スクリプトを無効にしている。
          # npm install は hook が --ignore-scripts を付けるが npm rebuild は付かないため、ここで合わせる。
          npmRebuildFlags = "--ignore-scripts";
        };
      };
    in
    runCommand "agent-skill-${name}" { } ''
      if [ ! -f ${src}/SKILL.md ]; then
        echo "SKILL.md が無い: ${name} (${input}: ${path})" >&2
        exit 1
      fi
      mkdir -p $out/share/agent-skills
      cp -a ${src} $out/share/agent-skills/${name}
      chmod -R u+w $out/share/agent-skills/${name}
      : > $out/share/agent-skills/${name}/.nix-managed

      ${lib.optionalString (needsNodeModules src) ''
        # node_modules は実体でコピーする。.bin の相対 symlink は cp -a で保たれる。
        cp -a ${nodeModules}/node_modules $out/share/agent-skills/${name}/scripts/node_modules
        chmod -R u+w $out/share/agent-skills/${name}/scripts/node_modules
        # npm の管理ファイルで実行時に読まれず、store パスの参照が残るため出力へ持ち込まない。
        rm -f $out/share/agent-skills/${name}/scripts/node_modules/.package-lock.json

        # patchShebangs が書いた store のインタプリタ (node・bash など) を指す shebang を env に戻す。
        # 配置先 (~/.claude/skills) のコピーは、profile を上げてから次に agent-skills-sync を実行するまで古い store パスを指したままになる。
        # その間に GC されると実行できなくなるため戻す。戻した結果、スクリプトは PATH の先頭のインタプリタで動く (`npx --prefix` で呼ぶ運用と同じ)。
        # 対象は実体ファイルだけ (symlink は辿らない)。
        # 引数つきは `env -S` で渡す。`/nix/store/<hash-name>/bin/<interp>` の形に当てはまらないものはビルドを止めて知らせる。
        # インタプリタが env の場合は、先頭の store パスだけを /usr/bin/env に戻す。
        # `env -S /nix/store/<hash-name>/bin/<interp2> ...` は <interp2> を直接指す形に戻し、env を二重にしない。
        # 戻した後の先頭行に /nix/store/ が残るものもビルドを止める。
        shebang_re='^#!/nix/store/[^/[:space:]]+/bin/([^/[:space:]]+)([[:space:]]+(.*))?$'
        env_s_re='^-S[[:space:]]+/nix/store/[^/[:space:]]+/bin/([^/[:space:]]+)([[:space:]]+(.*))?$'
        find $out/share/agent-skills/${name} -path '*/scripts/node_modules/*' -type f -print0 |
          while IFS= read -r -d "" f; do
            if [ "$(head -c 12 "$f" | tr -d '\0')" = "#!/nix/store" ]; then
              line="$(head -n 1 "$f")"
              if [[ "$line" =~ $shebang_re ]]; then
                interp="''${BASH_REMATCH[1]}"
                args="''${BASH_REMATCH[3]}"
                if [ "$interp" = env ] && [[ "$args" =~ $env_s_re ]]; then
                  interp="''${BASH_REMATCH[1]}"
                  args="''${BASH_REMATCH[3]}"
                  if [ -n "$args" ]; then
                    new="#!/usr/bin/env -S $interp $args"
                  else
                    new="#!/usr/bin/env $interp"
                  fi
                elif [ "$interp" = env ]; then
                  if [ -n "$args" ]; then
                    new="#!/usr/bin/env $args"
                  else
                    new="#!/usr/bin/env"
                  fi
                elif [ -n "$args" ]; then
                  new="#!/usr/bin/env -S $interp $args"
                else
                  new="#!/usr/bin/env $interp"
                fi
                if [[ "$new" == *"/nix/store/"* ]]; then
                  echo "store パスが残る shebang: $f: $line" >&2
                  exit 1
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

  agent-skills-sync = writeShellApplication {
    name = "agent-skills-sync";
    runtimeInputs = [
      rsync
      coreutils
      findutils
    ];
    text = ''
      src_root="''${AGENT_SKILLS_SRC:-$HOME/.nix-profile/share/agent-skills}"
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
  inherit agent-skill agent-skills-sync;
}
