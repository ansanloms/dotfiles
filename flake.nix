{
  description = "User package environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    # nixpkgs が unstable なので release ブランチではなく master を使う。
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # タグで固定する。新しいタグが出ると、Dependabot が url のタグと lock を上げる PR を出す。
    discord-cli = {
      url = "github:ansanloms/discord-cli/0.0.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Agent Skills の取得元。名前が skills- で始まる input を、下の overlay が集めて skills-ansanloms の nix/agent-skills.nix に渡す。
    # repo を足すときは、ここに 1 行足して `nix flake lock` を実行する。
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
      system = builtins.currentSystem;

      pkgsStable = import nixpkgs-stable { inherit system; };

      pkgs = import nixpkgs {
        inherit system;
        overlays = [
          # upstream は overlays 出力を廃止し packages.<system> のみ公開のため、そこから注入する。
          # codex はソースビルドの derivation で、ビルド済みの出力は cache.numtide.com から取得する (nix.conf と CI の extra-substituters)。
          (final: prev: { inherit (llm-agents.packages.${system}) claude-code codex; })

          (final: prev: { discord-cli = discord-cli.packages.${system}.default; })

          (final: prev: { claude-statusline = final.callPackage ./nix/claude-statusline.nix { }; })

          (final: prev: { md2html = final.callPackage ./nix/md2html.nix { }; })

          (final: prev: { git-worktree-select = final.callPackage ./nix/git-worktree-select.nix { }; })

          (final: prev: { aws-login-select = final.callPackage ./nix/aws-login-select.nix { }; })

          (final: prev: { host-open = final.callPackage ./nix/open.nix { }; })

          (final: prev: { host-open-listen = final.callPackage ./nix/host-open-listen.nix { }; })

          # nixpkgs の `bee` は別物 (ethersphere/bee) のため attribute 名を分けている。
          (final: prev: { backlog-bee-cli = final.callPackage ./nix/backlog-bee-cli.nix { }; })

          (final: prev: { quint-language-server = final.callPackage ./nix/quint-language-server.nix { }; })

          (final: prev: { mw = final.callPackage ./nix/mw.nix { }; })

          (final: prev: { sonarqube-cli = final.callPackage ./nix/sonarqube-cli.nix { }; })

          (final: prev: { gwscli = final.callPackage ./nix/gwscli.nix { }; })

          (final: prev: { moddable-sdk = final.callPackage ./nix/moddable-sdk.nix { }; })

          (final: prev: { kotlin-lsp = final.callPackage ./nix/kotlin-lsp.nix { }; })

          (
            final: prev:
            let
              skills = final.callPackage "${inputs.skills-ansanloms}/nix/agent-skills.nix" {
                sources = nixpkgs.lib.filterAttrs (name: _: nixpkgs.lib.hasPrefix "skills-" name) inputs // {
                  skills-local = ./dot_agents;
                };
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
        paths = import ./nix/packages.nix pkgs;
      };

      homeConfigurations.${builtins.getEnv "USER"} = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./nix/home.nix ];
        extraSpecialArgs = {
          user = builtins.getEnv "USER";
          homeDirectory = builtins.getEnv "HOME";
        };
      };
    };
}
