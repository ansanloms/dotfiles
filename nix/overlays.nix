{ inputs, system }:
let
  inherit (inputs.nixpkgs) lib;
in
[
  # upstream は overlays 出力を廃止し packages.<system> のみ公開のため、そこから注入する。
  # codex はソースビルドの derivation で、ビルド済みの出力は cache.numtide.com から取得する (nix.conf と CI の extra-substituters)。
  (final: prev: { inherit (inputs.llm-agents.packages.${system}) claude-code codex; })

  (final: prev: { discord-cli = inputs.discord-cli.packages.${system}.default; })

  # nix/pkgs/ のディレクトリ名が、そのまま attribute 名になる。
  (
    final: prev:
    lib.mapAttrs (name: _: final.callPackage (./pkgs + "/${name}") { }) (
      lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./pkgs)
    )
  )

  (
    final: prev:
    let
      skills = final.callPackage "${inputs.skills-ansanloms}/nix/agent-skills.nix" {
        sources = lib.filterAttrs (name: _: lib.hasPrefix "skills-" name) inputs // {
          skills-local = ../agents;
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
      if lib.versionOlder prev.bun.version "1.5.0" then
        prev.bun.overrideAttrs (
          finalAttrs: prevAttrs: {
            version = "1.5.0";
            __intentionallyOverridingVersion = true;
            passthru = prevAttrs.passthru // {
              sources = {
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

]
