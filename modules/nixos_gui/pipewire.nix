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
        "${xdgRel.configHome}/pulse"
        "${xdgRel.stateHome}/wireplumber" # Default devices and per-device volumes
      ];
    }
  ) config.home-manager.users;

  environment.systemPackages = [
    pkgs.pulseaudio # Provides `pactl`, which is required by some apps (e.g. sonic-pi)
    # `jack.enable` is deprecated (global LD_LIBRARY_PATH), run JACK apps via `pw-jack <app>` instead
    # pkgs.pipewire.jack
  ];

  # https://nixos.wiki/wiki/PipeWire
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  security.rtkit.enable = true; # rtkit lets Pipewire use the real-time scheduler for lower latency.
}
