{
  description = "User package environment";

  # inputs: この flake が依存する外部ソースを定義。
  inputs = {
    # nixpkgs: パッケージリポジトリ。nixos-unstable は最新パッケージが入るチャンネル。
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # nixpkgs-stable: unstable で build が壊れているパッケージの退避先。対象と理由は overlay 側のコメントを参照。
    # unstable 側で直ったらその項目を overlay から外し、overlay で pkgsStable を参照する項目が全て外れたらこの input も削除する。
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    # home-manager: packages.nix の導入に使う。nixpkgs が unstable なので release ブランチではなく master を使う。
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # llm-agents: Claude Code を含む AI コーディングエージェント群を配布する flake (numtide、毎日自動更新)。
    llm-agents.url = "github:numtide/llm-agents.nix";

    # discord-cli: 自前の Discord CLI (discord コマンド)。版はタグで固定する。新しいタグが出ると、Dependabot が url のタグと lock を上げる PR を出す。
    # nixpkgs は follows で揃える。
    discord-cli = {
      url = "github:ansanloms/discord-cli/0.0.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Agent Skills の取得元。名前が skills- で始まる input を、下の overlay が集めて skills-ansanloms の nix/agent-skills.nix に渡す。
    # repo を足すときは、ここに 1 行足して `nix flake lock path:dot_config/nix` を実行する。
    skills-ansanloms = {
      url = "github:ansanloms/skills";
      flake = false;
    };
    skills-mizchi = {
      url = "github:mizchi/skills";
      flake = false;
    };
    skills-yomiyasu = {
      url = "github:nanaism/yomiyasu";
      flake = false;
    };
  };

  # outputs: inputs を受け取り、この flake が提供するものを定義する。
  outputs =
    inputs@{
      nixpkgs,
      nixpkgs-stable,
      home-manager,
      llm-agents,
      discord-cli,
      ...
    }:
    let
      # builtins.currentSystem: 実行環境のアーキテクチャ (例: "x86_64-linux")。
      system = builtins.currentSystem;

      pkgsStable = import nixpkgs-stable { inherit system; };

      pkgs = import nixpkgs {
        inherit system;
        overlays = [
          # llm-agents の claude-code (prebuilt) と codex で nixpkgs 版を上書きする。
          # upstream は overlays 出力を廃止し packages.<system> のみ公開のため、そこから注入する。
          # codex はソースビルドの derivation で、ビルド済みの出力は cache.numtide.com から取得する (nix.conf と CI の extra-substituters)。
          (final: prev: { inherit (llm-agents.packages.${system}) claude-code codex; })

          # 自前の discord-cli (Discord REST API を操作する CLI。discord コマンド) を input の packages から注入する。
          (final: prev: { discord-cli = discord-cli.packages.${system}.default; })

          # 自前配布の claude-statusline (Claude Code の statusline レンダラ) を callPackage で注入する。
          (final: prev: { claude-statusline = final.callPackage ./claude-statusline.nix { }; })

          # 自前配布の md2html (markdown → 自己完結 HTML 変換 CLI) を callPackage で注入する。
          (final: prev: { md2html = final.callPackage ./md2html.nix { }; })

          # リポジトリ内の shell スクリプト git-worktree-select (fzf で worktree を選ぶ) を callPackage で注入する。
          (final: prev: { git-worktree-select = final.callPackage ./git-worktree-select.nix { }; })

          # リポジトリ内の shell スクリプト aws-login-select (fzf で AWS profile を選んで aws login) を callPackage で注入する。
          (final: prev: { aws-login-select = final.callPackage ./aws-login-select.nix { }; })

          # リポジトリ内の shell スクリプト host-open (バイナリ名は open。WSL では直接、devcontainer では FIFO 経由で Windows 側の既定ハンドラで開く。どちらでもなく xdg-open がある環境では xdg-open に渡す) を callPackage で注入する。
          (final: prev: { host-open = final.callPackage ./open.nix { }; })

          # リポジトリ内の shell スクリプト host-open-listen (open が FIFO に書いた対象を Windows 側の既定ハンドラで開く) を callPackage で注入する。
          (final: prev: { host-open-listen = final.callPackage ./host-open-listen.nix { }; })

          # nixpkgs 未収録の backlog-bee-cli (Backlog CLI の bee コマンド) を callPackage で注入する。
          # nixpkgs の `bee` は別物 (ethersphere/bee) のため attribute 名を分けている。
          (final: prev: { backlog-bee-cli = final.callPackage ./backlog-bee-cli.nix { }; })

          # nixpkgs 未収録の quint-language-server (Quint の言語サーバ) を callPackage で注入する。
          (final: prev: { quint-language-server = final.callPackage ./quint-language-server.nix { }; })

          # nixpkgs の mw (markwhen の CLI) は 2023-08-04 のソースで現行記法を解釈しないため、
          # 上流 HEAD を自前でビルドする derivation で差し替える。
          (final: prev: { mw = final.callPackage ./mw.nix { }; })

          # nixpkgs 未収録の sonarqube-cli (sonar コマンド) を callPackage で注入する。
          (final: prev: { sonarqube-cli = final.callPackage ./sonarqube-cli.nix { }; })

          # nixpkgs 未収録の gwscli (Google Workspace の公式 CLI) を callPackage で注入する。
          # nixpkgs の `gws` は別物 (コミュニティ管理の googleworkspace/cli)。
          (final: prev: { gwscli = final.callPackage ./gwscli.nix { }; })

          # nixpkgs 未収録の Moddable SDK CLI ツール (mcconfig 等) を callPackage で注入する。
          (final: prev: { moddable-sdk = final.callPackage ./moddable-sdk.nix { }; })

          # nixpkgs 未収録の JetBrains 公式 Kotlin LSP (kotlin-lsp) を callPackage で注入する。
          (final: prev: { kotlin-lsp = final.callPackage ./kotlin-lsp.nix { }; })

          # Agent Skills の導入 (agent-skill: packages.nix で skill 1 件を宣言する関数) と、
          # 指定先への同期 (agent-skills-sync) を注入する。取得元は名前が skills- で始まる input。
          # 仕組み自体 (nix/agent-skills.nix) は skills-ansanloms (ansanloms/skills) から取り込む。
          (
            final: prev:
            let
              skills = final.callPackage "${inputs.skills-ansanloms}/nix/agent-skills.nix" {
                sources = nixpkgs.lib.filterAttrs (name: _: nixpkgs.lib.hasPrefix "skills-" name) inputs;
              };
            in
            {
              inherit (skills) agent-skill agent-skills-sync;
            }
          )

          # nixpkgs の bun が 1.5.0 未満の間だけ 1.5.0 に上書きする (NixOS/nixpkgs#605407 が nixos-unstable に届いたら外す)。
          # 条件を付けているのは、外し忘れたまま nixpkgs が 1.5.1 以降へ進んだときに 1.5.0 へ固定しないため。
          (final: prev: {
            bun =
              if nixpkgs.lib.versionOlder prev.bun.version "1.5.0" then
                prev.bun.overrideAttrs (
                  finalAttrs: prevAttrs: {
                    version = "1.5.0";
                    __intentionallyOverridingVersion = true;
                    passthru = prevAttrs.passthru // {
                      sources = {
                        "aarch64-darwin" = final.fetchurl {
                          url = "https://github.com/oven-sh/bun/releases/download/bun-v${finalAttrs.version}/bun-darwin-aarch64.zip";
                          hash = "sha256-8ZTCyXwYzzseVbW+hrzG8x2PthThltomaYbfRAJ+bmc=";
                        };
                        "aarch64-linux" = final.fetchurl {
                          url = "https://github.com/oven-sh/bun/releases/download/bun-v${finalAttrs.version}/bun-linux-aarch64.zip";
                          hash = "sha256-JPAjC8twdHz0iSAZeiK6TgV9Z2NjgaOnZLanf3Bi8Vk=";
                        };
                        "x86_64-linux" = final.fetchurl {
                          url = "https://github.com/oven-sh/bun/releases/download/bun-v${finalAttrs.version}/bun-linux-x64-baseline.zip";
                          hash = "sha256-leV+7L4V1FcLA1O60Onu4zZWyKTlM67oZ3ga2+LacB0=";
                        };
                      };
                    };
                  }
                )
              else
                prev.bun;
          })

          # bun は libstdc++ をリンクしておらず sharp 等のネイティブモジュールの dlopen が失敗するため、NEEDED に足す。
          # dlopen した .node の依存は bun の RUNPATH だけでは解決されない。足した NEEDED の RUNPATH は、後で走る autoPatchelfHook が入れる。
          (final: prev: {
            bun = prev.bun.overrideAttrs (
              prevAttrs:
              final.lib.optionalAttrs final.stdenv.hostPlatform.isLinux {
                buildInputs = (prevAttrs.buildInputs or [ ]) ++ [ final.stdenv.cc.cc.lib ];
                postFixup = (prevAttrs.postFixup or "") + ''
                  patchelf --add-needed libstdc++.so.6 $out/bin/bun
                '';
              }
            );
          })

          # unstable で build が壊れているパッケージは stable から取る。
          # - hadolint: 依存の spdx / language-docker が GHC 9.12 同梱の Cabal-syntax を受け付けず configure で落ちる
          #   (NixOS/nixpkgs#594855、修正 NixOS/nixpkgs#596044 が nixos-unstable に届いたら外す)
          # unstable 側で直ったらその項目を外す。pkgsStable を参照する項目が全て外れたら nixpkgs-stable input も削除する。
          # 外してよいかは、該当行を外して nix build が通るかで確認する。
          (final: prev: {
            hadolint = pkgsStable.hadolint;
          })
        ];
        config.android_sdk.accept_license = true;
        config.allowUnfreePredicate =
          pkg:
          builtins.elem (nixpkgs.lib.getName pkg) [
            "android-sdk-build-tools"
            "android-sdk-cmdline-tools"
            "android-sdk-emulator"
            "android-sdk-platform-tools"
            "android-sdk-platforms"
            "android-sdk-system-image-36-google_apis-x86_64"
            "build-tools"
            "claude"
            "claude-code"
            "cmdline-tools"
            "emulator"
            "google-chrome"
            "gwscli"
            "platform-tools"
            "platforms"
            "system-image-36-google_apis-x86_64"
          ];
      };
    in
    {
      packages.${system}.default = pkgs.buildEnv {
        name = "home-packages";
        paths = import ./packages.nix pkgs;
      };

      homeConfigurations.${builtins.getEnv "USER"} = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
        extraSpecialArgs = {
          user = builtins.getEnv "USER";
          homeDirectory = builtins.getEnv "HOME";
        };
      };
    };
}
