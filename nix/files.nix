{
  config,
  lib,
  pkgs,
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
    ".bash_aliases".source = ../config/bash/bash_aliases;
    ".bash_profile".source = ../config/bash/bash_profile;
    ".bashrc".source = ../config/bash/bashrc;
    ".inputrc".source = ../config/readline/inputrc;
    ".ripgreprc".source = ../config/ripgrep/ripgreprc;
    ".shenv".source = ../config/shell/shenv;
    ".zprofile".source = ../config/zsh/zprofile;
    ".zshenv".source = ../config/zsh/zshenv;
    ".zshrc".source = ../config/zsh/zshrc;

    ".agents/AGENTS.md".source = ../agents/AGENTS.md;
    ".agents/persona.md".source = ../agents/persona.md;
    ".agents/rules".source = ../agents/rules;

    ".claude/CLAUDE.md".source = ../agents/AGENTS.md;
    ".claude/rules".source = ../agents/rules;
    ".claude/agents".source = ../claude/agents;
    ".claude/output-styles/persona.md".source = ../agents/persona.md;
    ".claude/settings.json".source = linkToRepo "claude/settings.json";

    # WSL 以外のホストに大きなフォントを取得させない。
    ".local/share/dotfiles/windows-fonts" = lib.mkIf (builtins.getEnv "WSL_DISTRO_NAME" != "") {
      source = pkgs.callPackage ./windows-fonts.nix { };
    };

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
    "just".source = ../config/just;
    "nix/nix.conf".source = ../config/nix/nix.conf;
    "nvim".source = linkToRepo "config/nvim";
    "sheldon".source = ../config/sheldon;
    "starship.toml".source = ../config/starship.toml;
    "zellij".source = ../config/zellij;
    "zsh/prompt.zsh".source = ../config/zsh/prompt.zsh;
  };
}
