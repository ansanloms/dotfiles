{
  user,
  homeDirectory,
  ...
}:
{
  imports = [
    ./files.nix
    ./packages.nix
    ./shell.nix
  ];

  home = {
    username = user;
    inherit homeDirectory;
    stateVersion = "26.11";
  };
  programs.home-manager.enable = true;
}
