{
  lib,
  pkgs,
  xdgRel,
  ...
}:
{
  ## BEGIN peripherals.nix
  services.playerctld.enable = true; # playerctl
  ## END peripherals.nix

  ## BEGIN fonts.nix
  # This allows fontconfig to discover fonts and configurations installed through home.packages, but I manage fonts at
  # system-level, not user-level
  # fonts.fontconfig.enable = true;
  ## END fonts.nix

  ## BEGIN gpg.nix
  services.gpg-agent.pinentry.package = pkgs.pinentry-qt; # GPG agent with pinentry-qt
  ## END gpg.nix

  ## BEGIN syncthing_tray.nix
  services.syncthing.tray.enable = true; # Only supports Linux platform
  home.persistence."/persistent".files = lib.singleton {
    file = "${xdgRel.configHome}/syncthingtray.ini";
    # QSettings saves via write-temp-then-rename, which fails on a bind-mounted file but follows a symlink
    method = "symlink";
  };
  ## END syncthing_tray.nix

  ## BEGIN browsers.nix
  # profile-sync-daemon, current broken on Chrome with impermanence
  # services.psd.enable = true;
  # Enable Ozone Wayland support in Chromium and Electron based applications
  home.sessionVariables.NIXOS_OZONE_WL = "1";
  ## END browsers.nix
  ## START game.nix
  home.persistence."/persistent".directories = [ "${xdgRel.dataHome}/wine" ];
  programs.lutris.enable = true;
  ## END game.nix
  ## START cursor.nix
  home.pointerCursor.hyprcursor.enable = true;
  ## END cursor.nix
}
