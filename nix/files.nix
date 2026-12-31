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
  home.file =
    lib.genAttrs
      [
        ".bash_aliases"
        ".bash_profile"
        ".bashrc"
        ".inputrc"
        ".ripgreprc"
        ".shenv"
        ".zprofile"
        ".zshenv"
        ".zshrc"
      ]
      (name: {
        source = ../. + "/dot_${lib.removePrefix "." name}";
      })
    // {
      ".agents/AGENTS.md".source = ../dot_agents/AGENTS.md;
      ".agents/persona.md".source = ../dot_agents/persona.md;
      ".agents/rules".source = ../dot_agents/rules;

      ".claude/CLAUDE.md".source = ../dot_agents/AGENTS.md;
      ".claude/rules".source = ../dot_agents/rules;
      ".claude/agents".source = ../dot_claude/agents;
      ".claude/output-styles/persona.md".text = ''
        ---
        description: 昭和の職人の常体で、結論から短く答える
        keep-coding-instructions: true
        ---

      ''
      + builtins.readFile ../dot_agents/persona.md;
      ".claude/settings.json".source = linkToRepo "dot_claude/settings.json";

      ".codex/AGENTS.md".text = lib.concatStringsSep "\n" (
        map builtins.readFile [
          ../dot_agents/AGENTS.md
          ../dot_agents/persona.md
          ../dot_agents/rules/dev-workflow.md
          ../dot_agents/rules/git.md
          ../dot_agents/rules/terminology.md
          ../dot_agents/rules/tips.md
        ]
      );

      # fonts.fontconfig は使わず ~/.local/share/fonts に置く。/etc/fonts の無いホストがあるため。
      ".local/share/fonts/moralerspace-hwjpdoc".source =
        "${pkgs.moralerspace-hwjpdoc}/share/fonts/moralerspace-hwjpdoc";
    };

  xdg.configFile = {
    "alacritty".source = ../dot_config/alacritty;
    "ghostty".source = ../dot_config/ghostty;
    "git/config".source = ../dot_config/git/config;
    "git/ignore".source = ../dot_config/git/ignore;
    "just".source = ../dot_config/just;
    "nix/nix.conf".source = ../dot_config/nix/nix.conf;
    "nvim".source = linkToRepo "dot_config/nvim";
    "sheldon".source = ../dot_config/sheldon;
    "starship.toml".source = ../dot_config/starship.toml;
    "wezterm".source = ../dot_config/wezterm;
    "zellij".source = ../dot_config/zellij;
    "zsh".source = ../dot_config/zsh;
  };
}
