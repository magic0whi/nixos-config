{
  config,
  const,
  mylib,
  pkgs,
  ...
}:
{
  environment.persistence."/persistent".users.${const.username}.directories =
    let
      hm_cfg = config.home-manager.users.${const.username};
      xdgRel = mylib.xdgRelTo hm_cfg.xdg hm_cfg.home.homeDirectory;
    in
    [
      ".steam"
      "${xdgRel.dataHome}/Steam"
    ];
  programs.steam = {
    enable = true;
    # This also enables programs.gamescope.enable
    gamescopeSession.enable = true;
    # Packages only available to Steam
    # Use `steam-run` to run Steam FHS, e.g. `steam-run gamescope`
    extraPackages = with pkgs; [ gamescope ];
  };
}
