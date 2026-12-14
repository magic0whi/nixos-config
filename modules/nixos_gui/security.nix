{
  config,
  lib,
  pkgs,
  ...
}:
{
  # polkitd only reads actions from the system profile (`/run/current-system/sw/share/polkit-1/actions`), so the one
  # shipped by home-manager is invisible, which breaks KeePassXC's Quick Unlock ("Polkit authorisation failed").
  # Installing KeePassXC via environment.systemPackages fixes this.
  environment.systemPackages = [ pkgs.keepassxc ]; # Offline password manager, provides both CLI and GUI

  # Let D-Bus start KeePassXC on demand when an app asks for `org.freedesktop.secrets` (e.g. Chrome at launch).
  services.dbus.packages = [
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" (
      ''
        [D-BUS Service]
        Name=org.freedesktop.secrets
        Exec=${lib.getExe pkgs.keepassxc}
      ''
      # When xdg autostart on, SystemdService routes activation to the XDG-autostart
      # unit with only `Exec=`, a request racing the autostart at login spawns a
      # second KeePassXC that grabs the bus name.
      +
        lib.optionalString (lib.any (hm_cfg: hm_cfg.programs.keepassxc.autostart) (lib.attrValues config.home-manager.users))
          ''
            SystemdService=app-org.keepassxc.KeePassXC@autostart.service
          ''
    ))
  ];
}
