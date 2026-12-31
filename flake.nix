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

    # タグで固定する。新しいタグが出ると、Dependabot が url のタグと lock を上げる PR を出す。
    discord-cli = {
      url = "github:ansanloms/discord-cli/0.0.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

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
    in
    {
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
