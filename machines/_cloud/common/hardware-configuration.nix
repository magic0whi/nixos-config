{
  lib,
  modulesPath,
  pkgs,
  ...
}:
{
  # - Run `nixos-generate-config --show-hardware-config` to show Shared across cloud providers and systems.
  # - Per-provider extras live in machines/_<provider> and machines/<system>/<provider>/_common.
  # - `nixpkgs.hostPlatform` is set by machines/_cloud/default.nix
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.initrd.availableKernelModules = [
    "virtio_scsi"
    "sd_mod"
  ];
  boot.kernelParams = [
    "consoleblank=0"
  ]
  # Serial console: PL011 on aarch64, 8250 UART on x86
  ++ (
    if pkgs.stdenv.hostPlatform.isAarch64 then
      [
        "console=ttyAMA0,115200"
        "earlycon"
      ]
    else
      [
        "console=ttyS0,115200"
        "earlyprintk=ttyS0,115200"
      ]
  );

  networking.useDHCP = lib.mkDefault true;
}
