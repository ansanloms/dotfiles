# 導入するパッケージの一覧。
# flake.nix から `import ./packages.nix pkgs` で読み込まれ、buildEnv の paths になる。
# 用途別の群に分けて並べる。群内はアルファベット順。新しいパッケージは該当する群へ入れ、該当が無ければ群を足す。
pkgs:
with pkgs;
[
  # shell / 基盤
  curl
  glibcLocales
  host-open # リポジトリ内の shell スクリプト (バイナリ名は open。Windows 側の既定ハンドラで開く)
  host-open-listen # リポジトリ内の shell スクリプト (devcontainer の open を受ける WSL 側の受け口)
  less
  openssh
  sheldon
  sshpass
  starship
  wsl2-ssh-agent # WSL から Windows 側の ssh-agent.exe (OpenSSH Authentication Agent) へ橋渡しする
  zsh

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
  git-worktree-select # リポジトリ内の shell スクリプト (fzf で worktree を選ぶ)

  # dotfiles
  chezmoi

  # 言語ランタイム / toolchain
  bun
  deno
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
  phpactor
  tombi
  vscode-langservers-extracted
  vtsls
  vue-language-server
  yaml-language-server

  # クラウド / インフラ
  awscli2
  aws-login-select # リポジトリ内の shell スクリプト (fzf で AWS profile を選んで aws login)
  cf # Cloudflare の CLI (Cloud Foundry の cloudfoundry-cli とは別物)
  cloudflared
  google-cloud-sdk
  gwscli # Google Workspace の公式 CLI (nixpkgs の gws とは別物)
  ssm-session-manager-plugin

  # ネットワーク / 証明書
  mkcert
  nssTools # certutil / pk12util 等 (mkcert が Firefox/Chromium の NSS DB へ CA を入れる際に certutil を使う)

  # データベース
  percona-toolkit
  postgresql

  # AI エージェント
  agent-skills-sync
  apm-cli
  claude-code
  claude-statusline
  codex
  discord-cli

  # Agent Skills (取得元は flake.nix の skills-* の input。配置は agent-skills-sync)
  (agent-skill "skills-ansanloms" "adr")
  (agent-skill "skills-ansanloms" "github-actions")
  (agent-skill "skills-ansanloms" "infra-architecture")
  (agent-skill "skills-ansanloms" "ja-tech-proofread")
  (agent-skill "skills-ansanloms" "nvim-remote")
  (agent-skill "skills-ansanloms" "worktree")
  (agent-skill "skills-ansanloms" "zellij-pane")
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
  mw # markwhen の CLI
  python3Packages.psd-tools

  # フォント
  dejavu_fonts
  noto-fonts-cjk-sans
  noto-fonts-cjk-serif
]
