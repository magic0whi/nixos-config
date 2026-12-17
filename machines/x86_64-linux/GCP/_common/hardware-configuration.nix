{ config, lib, ... }:
{
  boot.kernelParams = [ "intel_iommu=off" ];
  # Extra 2G disk attached for the nixos-anywhere kexec installer; reuse it as swap.
  # Root is LUKS, so encrypt it with a throwaway key each boot (wipes the old swap signature)
  swapDevices = lib.singleton {
    device = "/dev/disk/by-id/scsi-0Google_PersistentDisk_${lib.toLower config.networking.hostName}-swap-tmp";
    # `once` discards the whole disk when swap is turned on, and `pages` discards pages as they're freed.
    # Make swapon issue TRIM: whole device at swapon, then freed pages
    discardPolicy = "both";
    randomEncryption = {
      enable = true;
      allowDiscards = true;
    };
    options = [ "nofail" ]; # Don't hang the boot if the disk is detached
  };
}
