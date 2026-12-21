{
  config,
  const,
  lib,
  ...
}:
{
  vars.hostAddrs.${config.networking.hostName} = {
    easytier = {
      ipv4 = "10.0.0.11/24";
      ipv6 = "fdfe:dcba:9877::11/64";
    };
    wire.name = "end1";
  };
  users.users.${const.username}.initialHashedPassword = const.hashes.initial_hashed_password;
  boot.loader.systemd-boot.enable = false;
  # Write an explicit `FDT` line to extlinux.conf instead of relying on the vendor
  # U-Boot's `fdtfile`
  hardware.deviceTree.name = "starfive/jh7110-starfive-visionfive-2-v1.3b.dtb";
  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200"
    "earlycon=sbi"
    # kmscon renders in software (no render node), so keep the framebuffer at 1080p
    "video=HDMI-A-1:1920x1080@60"
  ];

  # Since VF2 is now under a sing-box gateway, don't autostart
  systemd.services.sing-box.wantedBy = lib.mkForce [ ];
}
