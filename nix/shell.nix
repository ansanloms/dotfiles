{
  config,
  lib,
  pkgs,
  ...
}:
let
  # WSL かどうかは実行時にしか分からないので、Nix の条件にせずシェルのテキストで持ち、zsh と bash の両方へ入れる。
  wslEnv = ''
    is-wsl() {
      [[ -f /proc/sys/fs/binfmt_misc/WSLInterop ]]
    }

    if is-wsl; then
      if [ -d "/mnt/c/Users/$(whoami)" ]; then
        export USERPROFILE="/mnt/c/Users/$(whoami)"
      else
        export USERPROFILE="/mnt/c/Users/$(ls /mnt/c/Users | grep -v -E 'Public|Default|All Users|defaultuser0' | head -n1)"
      fi
    fi
  '';

  wslSshAgent = ''
    # WSL では Windows 側の ssh-agent.exe を使う。
    # @see https://github.com/mame/wsl2-ssh-agent
    if is-wsl && type wsl2-ssh-agent > /dev/null 2>&1; then
      eval "$(wsl2-ssh-agent)"
    fi
  '';
in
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
      envExtra = wslEnv;
      initContent = ''
        source ${../config/zsh/prompt.zsh}

        ${wslSshAgent}
        git() {
          if [[ "$1" == "wt" && "$2" == "ls" ]]; then
            local dir
            dir=$(command git worktree-select)
            [[ -n "$dir" ]] && cd "$dir"
          else
            command git "$@"
          fi
        }

        # aws login は fzf で profile を選んで実行する。
        aws() {
          if [[ "$1" == "login" && "$2" != "help" ]]; then
            local arg
            for arg in "$@"; do
              if [[ "$arg" == "--profile" || "$arg" == --profile=* ]]; then
                command aws "$@"
                return
              fi
            done
            shift
            command aws-login-select "$@"
          else
            command aws "$@"
          fi
        }
      '';
    };

    bash = {
      enable = true;
      # 生成される .bashrc は hm-session-vars.sh を読まない。非ログインの対話 bash にも session 変数を通す。
      bashrcExtra = ''
        . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"

        ${wslEnv}
      '';
      initExtra = wslSshAgent;
    };

    starship = {
      enable = true;
      # zsh のプロンプトは config/zsh/prompt.zsh で組む。
      enableZshIntegration = false;
    };
  };
}
