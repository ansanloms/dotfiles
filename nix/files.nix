{
  config,
  lib,
  homeDirectory,
  ...
}:
let
  repo = "${homeDirectory}/dev/github.com/ansanloms/dotfiles";

  # アプリ自身が書き込むものは、store 経由だと読み取り専用になるので作業ツリーへ symlink する。
  linkToRepo = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
in
{
  home.file = {
    ".inputrc".source = ../config/readline/inputrc;
    ".ripgreprc".source = ../config/ripgrep/ripgreprc;

    ".agents/AGENTS.md".source = ../agents/AGENTS.md;
    ".agents/persona.md".source = ../agents/persona.md;
    ".agents/rules".source = ../agents/rules;

    ".claude/CLAUDE.md".source = ../agents/AGENTS.md;
    ".claude/rules".source = ../agents/rules;
    ".claude/agents".source = ../claude/agents;
    ".claude/output-styles/persona.md".source = ../agents/persona.md;
    ".claude/settings.json".source = linkToRepo "claude/settings.json";

    ".codex/config.toml".source = linkToRepo "codex/config.toml";
    ".codex/AGENTS.md".text = lib.concatStringsSep "\n" (
      map builtins.readFile [
        ../agents/AGENTS.md
        ../agents/persona.md
        ../agents/rules/dev-workflow.md
        ../agents/rules/git.md
        ../agents/rules/terminology.md
        ../agents/rules/tips.md
      ]
    );
  };

  xdg.configFile = {
    "git/config".source = ../config/git/config;
    "git/ignore".source = ../config/git/ignore;
    "just/justfile".source = ../config/just/justfile;
    "nix/nix.conf".source = ../config/nix/nix.conf;
    "nvim".source = linkToRepo "config/nvim";
    "zellij".source = ../config/zellij;
  };
}
