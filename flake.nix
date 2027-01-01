{
  description = "User package environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # nixpkgs が unstable なので release ブランチではなく master を使う。
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # Agent Skills の取得元。名前が skills- で始まる input を、nix/overlays.nix の overlay が集めて skills-ansanloms の nix/agent-skills.nix に渡す。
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
      home-manager,
      ...
    }:
    let
      system = builtins.currentSystem;

      pkgs = import nixpkgs {
        inherit system;
        overlays = import ./nix/overlays.nix { inherit inputs system; };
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
            "sonarqube-cli"
            "system-image-36-google_apis-x86_64"
          ];
      };

      # 端末ごとのモジュール。会社用の設定等、このリポジトリに置かないものをここから読み込む。
      localModule = /. + "${builtins.getEnv "HOME"}/.config/home-manager/work.nix";
    in
    {
      homeConfigurations.${builtins.getEnv "USER"} = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./nix/home.nix ] ++ pkgs.lib.optional (builtins.pathExists localModule) localModule;
        extraSpecialArgs = {
          user = builtins.getEnv "USER";
          homeDirectory = builtins.getEnv "HOME";
        };
      };
    };
}
