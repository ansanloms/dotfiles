# 用途別の群に分けて並べる。群内はアルファベット順。新しいパッケージは該当する群へ入れ、該当が無ければ群を足す。
{ pkgs, ... }:
{
  home.packages =
    with pkgs;
    [
      # shell / 基盤
      curl
      glibcLocales
      host-open # バイナリ名は open
      host-open-listen
      less
      openssh
      sshpass
      wsl2-ssh-agent

      # CLI ユーティリティ
      diffutils
      eza
      fzf
      gnutar
      htop
      jq
      just
      mdcat
      pandoc
      pueue
      ripgrep
      rsync
      unzip
      xz
      zip

      # ターミナルマルチプレクサ
      tmux
      zellij

      # エディタ
      neovim
      tree-sitter

      # git / forge
      backlog-bee-cli
      gh
      git
      git-crypt
      git-remote-codecommit
      git-worktree-select

      # 言語ランタイム / toolchain
      bun
      gcc
      go
      (gradle_9.override { java = jdk17; })
      jdk17
      nodejs_26
      python3
      rustup

      # nix
      deadnix
      nix
      nixfmt
      statix

      # lint / 開発ツール
      actionlint
      betterleaks
      devcontainer
      hadolint
      ktlint
      quint
      quint-language-server
      shellcheck
      sonar-scanner-cli
      sonarqube-cli
      zizmor

      # LSP サーバ
      docker-compose-language-service
      docker-language-server
      efm-langserver
      kotlin-lsp
      lua-language-server
      nixd
      phpactor
      tombi
      vscode-langservers-extracted
      vtsls
      vue-language-server
      yaml-language-server

      # クラウド / インフラ
      awscli2
      aws-login-select
      cf # Cloudflare の CLI (Cloud Foundry の cloudfoundry-cli とは別物)
      cloudflared
      google-cloud-sdk
      gwscli # nixpkgs の gws とは別物
      ssm-session-manager-plugin

      # ネットワーク / 証明書
      mkcert
      nssTools # mkcert が Firefox/Chromium の NSS DB へ CA を入れる際に certutil を使う

      # データベース
      percona-toolkit
      postgresql

      # AI エージェント
      agent-skills-sync
      apm-cli
      claude-code
      agent-statusline
      codex

      # Agent Skills
      (agent-skill "skills-ansanloms" "adr")
      (agent-skill "skills-ansanloms" "github-actions")
      (agent-skill "skills-ansanloms" "infra-architecture")
      (agent-skill "skills-ansanloms" "ja-tech-proofread")
      (agent-skill "skills-ansanloms" "nvim-remote")
      (agent-skill "skills-ansanloms" "worktree")
      (agent-skill "skills-ansanloms" "zellij-pane")
      (agent-skill "skills-local" "skills/review-loop")
      (agent-skill "skills-mizchi" "empirical-prompt-tuning")
      (agent-skill "skills-yomiyasu" "skills/yomiyasu")

      # 組み込み
      moddable-sdk
      platformio-core
    ]
    # Android (x86_64 のみ: Google の配布物が x86_64 の ELF。版は app 側の AGP の要件に合わせる。nix store は書き込めず、AGP は足りない部品を自動で入れられない)
    ++ lib.optionals stdenv.hostPlatform.isx86_64 [
      (androidenv.composeAndroidPackages {
        toolsVersion = null;
        platformVersions = [ "36" ];
        buildToolsVersions = [ "36.0.0" ];
        includeCmake = false;
        includeEmulator = true;
        includeSystemImages = true;
        systemImageTypes = [ "google_apis" ];
        abiVersions = [ "x86_64" ];
      }).androidsdk
    ]
    ++ [
      # ディスク / ISO イメージ
      dosfstools
      libisoburn # xorriso
      mtools

      # メディア / 文書 / GUI
      drawio
      ffmpeg
      google-chrome
      md2html
      mkvtoolnix
      mw
      python3Packages.psd-tools

      # フォント
      dejavu_fonts
      moralerspace-hwjpdoc
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      source-han-sans
    ];
}
