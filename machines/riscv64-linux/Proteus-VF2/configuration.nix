{
  config,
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
  # The U74 cores lack AES instructions; ChaCha20 is ~2x faster than the default AES-GCM
  services.easytier.instances.main.extraSettings.flags.encryption_algorithm = "chacha20";
  # Since VF2 is now under a sing-box gateway, don't autostart
  systemd.services.sing-box.wantedBy = lib.mkForce [ ];
  # BEGIN u-boot.nix
  boot = {
    loader = {
      systemd-boot.enable = false; # VF2 use U-Boot
      # Each distinct kernel + initrd takes ~83 MiB of the 511 MiB `/boot`; the
      # default of 20 generations fills it
      generic-extlinux-compatible.configurationLimit = 4;
    };
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200"
      "earlycon=sbi"
    ];
  };
  # Write an explicit `FDT` line to extlinux.conf instead of relying on the vendor U-Boot's `fdtfile`
  hardware.deviceTree.name = "starfive/jh7110-starfive-visionfive-2-v1.3b.dtb";
  # END u-boot.nix
}
