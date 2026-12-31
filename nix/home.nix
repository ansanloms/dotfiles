{
  pkgs,
  user,
  homeDirectory,
  ...
}:
{
  imports = [ ./files.nix ];

  home.username = user;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "26.11";
  home.packages = import ./packages.nix pkgs;
  programs.home-manager.enable = true;
}
