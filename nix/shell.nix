{
  config,
  lib,
  pkgs,
  ...
}:
{
  home = {
    shellAliases = {
      rm = "rm -i";
      cp = "cp -i";
      mv = "mv -i";
      ll = "ls -l";
      ls = "eza";
      vi = "nvim";
      vim = "nvim";
    };

    sessionVariables = {
      LANG = "ja_JP.UTF-8";
      LC_ALL = "ja_JP.UTF-8";
      LESSCHARSET = "utf-8";
      COLORTERM = "truecolor";
      RIPGREP_CONFIG_PATH = "$HOME/.ripgreprc";
      # gh は linux では open を既定のブラウザ候補として探さない。
      GH_BROWSER = "open";
    }
    # Android SDK (packages.nix の androidenv)。Gradle は ANDROID_HOME で SDK を探す。
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isx86_64 {
      ANDROID_HOME = "$HOME/.nix-profile/libexec/android-sdk";
    };

    # nix 製バイナリの glibc はシステムのロケールを参照しないため、
    # nix profile の glibcLocales (packages.nix) を LOCALE_ARCHIVE で指す。
    # hm-session-vars.sh は sh も読むので [[ ]] は使わない。
    sessionVariablesExtra = ''
      if [ -f "$HOME/.nix-profile/lib/locale/locale-archive" ]; then
        export LOCALE_ARCHIVE="$HOME/.nix-profile/lib/locale/locale-archive"
      fi
    '';

    sessionPath = [ "$HOME/.local/bin" ];
  };

  programs = {
    zsh = {
      enable = true;
      autosuggestion.enable = true;
      fastSyntaxHighlighting.enable = true;
      envExtra = ''
        source ${../config/shell/wsl-env.sh}
      '';
      initContent = ''
        source ${../config/zsh/prompt.zsh}

        source ${../config/shell/wsl-ssh-agent.sh}
        source ${../config/zsh/functions.zsh}
      '';
    };

    bash = {
      enable = true;
      # 生成される .bashrc は hm-session-vars.sh を読まない。非ログインの対話 bash にも session 変数を通す。
      bashrcExtra = ''
        . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"

        source ${../config/shell/wsl-env.sh}
      '';
      initExtra = ''
        source ${../config/shell/wsl-ssh-agent.sh}
      '';
    };
  };
}
