{
  lib,
  pkgs,
  xdgRel,
  ...
}:
{
  home.persistence."/persistent".directories = [ "${xdgRel.configHome}/google-chrome" ];
  # https://github.com/nix-community/home-manager/blob/master/modules/programs/chromium.nix
  programs.google-chrome = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
    enable = true;
    # https://wiki.archlinux.org/title/Chromium#Native_Wayland_support
    commandLineArgs = [
      "--ozone-platform-hint=auto"
      "--enable-wayland-ime" # Make it use text-input-v1, which works for kwin 5.27 and weston
      "--enable-features=HappyEyeballsV3" # chrome://flags/#happy-eyeballs-v3
      # "--enable-features=Vulkan" # Enable hardware acceleration - vulkan api
    ];

    # WARN: HM cannot manage google chrome policies/extension, Google Chrome only loads
    # external extensions from system-managed directorie
  };
}
