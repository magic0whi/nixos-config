{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
{
  environment.persistence."/persistent".users = lib.mapAttrs (
    _: hm_cfg:
    let
      xdgRel = mylib.xdgRelTo hm_cfg.xdg hm_cfg.home.homeDirectory;
    in
    {
      directories = [
        "${xdgRel.configHome}/keepassxc"
        # Recently opened databases and last-used state (`keepassxc.ini`) live in the cache dir since KeePassXC 2.7
        "${xdgRel.cacheHome}/keepassxc"
        # gnome-keyring: holds Chrome's cookie/password encryption key, losing it logs out every site
        {
          directory = "${xdgRel.dataHome}/keyrings";
          mode = "0700";
        }
      ];
    }
  ) config.home-manager.users;

  # polkitd only reads actions from the system profile (`/run/current-system/sw/share/polkit-1/actions`), so the one
  # shipped by home-manager is invisible, which breaks KeePassXC's Quick Unlock ("Polkit authorisation failed").
  # Installing KeePassXC via environment.systemPackages fixes this.
  environment.systemPackages = [ pkgs.keepassxc ]; # Offline password manager, provides both CLI and GUI

  services.gnome.gnome-keyring.enable = lib.mkDefault true;
  programs.seahorse.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  # Secret portal is handled by gnome-keyring
  xdg.portal.config.common."org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
}
