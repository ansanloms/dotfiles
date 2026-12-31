{
  pkgs,
  user,
  homeDirectory,
  ...
}:
{
  imports = [
    ./files.nix
    ./shell.nix
  ];

  home = {
    username = user;
    inherit homeDirectory;
    stateVersion = "26.11";
    packages = import ./packages.nix pkgs;
  };
  programs.home-manager.enable = true;
}
