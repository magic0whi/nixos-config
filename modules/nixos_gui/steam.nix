{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
{
  environment.persistence."/persistent".users = lib.mapAttrs (_: hm_cfg: {
    directories = [
      ".steam"
      "${(mylib.xdgRelTo hm_cfg.xdg hm_cfg.home.homeDirectory).dataHome}/Steam"
    ];
  }) config.home-manager.users;
  programs.steam = {
    enable = true;
    # This also enables programs.gamescope.enable
    gamescopeSession.enable = true;
    # Packages only available to Steam
    # Use `steam-run` to run Steam FHS, e.g. `steam-run gamescope`
    extraPackages = with pkgs; [ gamescope ];
  };
}
