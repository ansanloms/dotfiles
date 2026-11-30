# Claude Code の skill を flake input から束ね、~/.claude/skills へ同期する。
# 取得元は flake.nix の input (skills-*)。どの skill をどこから取り出すかは下の `skills` が唯一の一覧。
#
# 出力は同期プログラム `claude-skills-sync`。束 (skill を並べた store パス) は `passthru.bundle` に出す。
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
  skills-ansanloms,
  skills-mizchi,
  skills-yomiyasu,
}:

let
  # skill 名 → 取得元のディレクトリ。skill を足す・外すときはここを編集する。
  # 取り出し元に SKILL.md が無ければ bundle のビルドが失敗する (上流の改名・削除を build gate で止める)。
  skills = {
    adr = "${skills-ansanloms}/adr";
    github-actions = "${skills-ansanloms}/github-actions";
    infra-architecture = "${skills-ansanloms}/infra-architecture";
    ja-tech-proofread = "${skills-ansanloms}/ja-tech-proofread";
    nvim-remote = "${skills-ansanloms}/nvim-remote";
    worktree = "${skills-ansanloms}/worktree";
    empirical-prompt-tuning = "${skills-mizchi}/empirical-prompt-tuning";
    retrospective-codify = "${skills-mizchi}/retrospective-codify";
    yomiyasu = "${skills-yomiyasu}/skills/yomiyasu";
  };

  # 実行時依存 (node_modules) を要する skill。apm の post-install と同じ条件で判定する:
  # 取り出し元に scripts/package-lock.json があり、scripts/package.json の dependencies が空でない。
  # devDependencies だけの skill は対象外。判定は評価時に行う (取り出し元は flake input の store パス)。
  needsNodeModules =
    src:
    builtins.pathExists "${src}/scripts/package-lock.json"
    && builtins.pathExists "${src}/scripts/package.json"
    && (builtins.fromJSON (builtins.readFile "${src}/scripts/package.json")).dependencies or { } != { };

  # 該当 skill の node_modules。textlint などを `npx --no --prefix` で呼ぶため実体が要る。
  # importNpmLock は package-lock.json の resolved / integrity から依存を取得する (npmDepsHash 不要)。
  # devDependencies は入れない。
  nodeModules = lib.mapAttrs (
    _name: src:
    importNpmLock.buildNodeModules {
      npmRoot = "${src}/scripts";
      nodejs = nodejs_26;
      derivationArgs = {
        npmInstallFlags = "--omit=dev";
      };
    }
  ) (lib.filterAttrs (_name: needsNodeModules) skills);

  bundle = runCommand "claude-skills-bundle" { } ''
    mkdir -p $out/share/claude-skills

    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: src: ''
        if [ ! -f ${src}/SKILL.md ]; then
          echo "SKILL.md が無い: ${name} (${src})" >&2
          exit 1
        fi
        cp -a ${src} $out/share/claude-skills/${name}
        chmod -R u+w $out/share/claude-skills/${name}
        : > $out/share/claude-skills/${name}/.nix-managed
      '') skills
    )}

    # node_modules は実体でコピーする。.bin の相対 symlink は cp -a で保たれる。
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: nm: ''
        cp -a ${nm}/node_modules $out/share/claude-skills/${name}/scripts/node_modules
        chmod -R u+w $out/share/claude-skills/${name}/scripts/node_modules
        # npm の管理ファイルで実行時に読まれず、store パスの参照が残るため出力へ持ち込まない。
        rm -f $out/share/claude-skills/${name}/scripts/node_modules/.package-lock.json
      '') nodeModules
    )}

    # patchShebangs が書いた store のインタプリタ (node・bash など) を指す shebang を env に戻す。
    # 配置先のコピーは store のパスを GC から守らない。対象は実体ファイルだけ (symlink は辿らない)。
    # 引数つきは `env -S` で渡す。`/nix/store/<hash-name>/bin/<interp>` の形に当てはまらないものはビルドを止めて知らせる。
    shebang_re='^#!/nix/store/[^/[:space:]]+/bin/([^/[:space:]]+)([[:space:]]+(.*))?$'
    find $out/share/claude-skills -path '*/scripts/node_modules/*' -type f -print0 |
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
  '';

  sync = writeShellApplication {
    name = "claude-skills-sync";
    runtimeInputs = [
      rsync
      coreutils
      findutils
    ];
    text = ''
      bundle="${bundle}/share/claude-skills"
      dest="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"
      mkdir -p -- "$dest"

      # --checksum: store のファイルは mtime が固定で、サイズと mtime の比較では同サイズの変更を取りこぼす。
      # --chmod=u+w: store の読み取り専用 mode を引き継ぐと、辞書キャッシュを書けない。
      # --exclude=/scripts/.cache/: 実行時に作られる辞書キャッシュを同期で消さない。
      for src in "$bundle"/*/; do
        name="$(basename -- "$src")"
        if [ -L "$dest/$name" ]; then
          echo "警告: $dest/$name は symlink のため同期しない" >&2
          continue
        fi
        rsync -a --checksum --delete --chmod=u+w --exclude=/scripts/.cache/ -- "$src" "$dest/$name/"
      done

      # 束に無くなった skill の掃除。配置先の直下のディレクトリ (symlink は辿らない) のうち、
      # .nix-managed を持つものだけが対象。印の無いディレクトリには触れない。
      while IFS= read -r -d "" dir; do
        name="$(basename -- "$dir")"
        if [ -f "$dir/.nix-managed" ] && [ ! -e "$bundle/$name" ]; then
          rm -rf -- "''${dest:?}/''${name:?}"
        fi
      done < <(find "$dest" -mindepth 1 -maxdepth 1 -type d -print0)
    '';
  };
in
sync.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    inherit bundle;
  };
})
