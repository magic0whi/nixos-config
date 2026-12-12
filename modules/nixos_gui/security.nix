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

  # Let D-Bus start KeePassXC on demand when an app asks for `org.freedesktop.secrets`, so the secret service doesn't
  # depend on the autostart having already run (e.g. Chrome starting first). The provider must be enabled in KeePassXC
  # (Settings > Secret Service Integration), and only one provider can own the name at a time.
  services.dbus.packages = [
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" ''
      [D-BUS Service]
      Name=org.freedesktop.secrets
      Exec=${lib.getExe pkgs.keepassxc}
    '')
  ];
}
