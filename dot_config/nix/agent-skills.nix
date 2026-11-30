# Claude Code の skill を 1 件ずつ derivation にし、~/.claude/skills へ同期する。
# 入れる skill は packages.nix に `(agent-skill "<input 名>" "<path>")` で 1 行ずつ書く。
# 取得元は flake.nix の skills-* の input で、rev と narHash は flake.lock が持つ。
#
# 2 つを出す。
# - agent-skill: flake.nix の input 名と path から skill 1 件の derivation を返す関数。出力は $out/share/agent-skills/<name>/。
# - agent-skills-sync: profile (~/.nix-profile/share/agent-skills) から ~/.claude/skills へ同期するプログラム。本体は agent-skills/agent-skills-sync.sh。
#
# store への symlink にしないのは、skill が scripts/ 配下へ実行時にファイル (辞書キャッシュ・node_modules など) を書くため。
# 同期は skill 単位のコピーで行い、`.nix-managed` を持つディレクトリだけを管理対象として扱う。
# 実行時の依存は nix では入れない。skill が自分で用意する。
{
  lib,
  sources,
  runCommand,
  writeShellApplication,
  rsync,
  coreutils,
  findutils,
}:

let
  # flake.nix の skills-* の input 名から取得元を引く。無ければ input の追加を促して失敗する。
  fetchSource =
    input:
    sources.${input}
      or (throw "agent-skills: ${input} が flake.nix の input に無い (使えるもの: ${lib.concatStringsSep ", " (builtins.attrNames sources)})。dot_config/nix/flake.nix の input に足し、nix flake lock path:dot_config/nix を実行する");

  # skill 1 件の derivation。取り出し元に SKILL.md が無ければ失敗する (上流の改名・削除を build gate で止める)。
  # skill 名は path の basename。別 repo の同名 skill は buildEnv で衝突して失敗する。
  agent-skill =
    input: path:
    let
      name = baseNameOf path;
      src = "${fetchSource input}/${path}";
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
    '';

  # shebang と errexit nounset pipefail は writeShellApplication が付け、ビルド時に shellcheck を通す。
  agent-skills-sync = writeShellApplication {
    name = "agent-skills-sync";
    runtimeInputs = [
      rsync
      coreutils
      findutils
    ];
    text = builtins.readFile ./agent-skills/agent-skills-sync.sh;
  };
in
{
  inherit agent-skill agent-skills-sync;
}
