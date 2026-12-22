{ config, ... }:
{
  # VM.Standard.A1.Flex: 4 OCPU (Ampere Altra), 24 GB, 100 GB boot volume
  vars.hostAddrs.${config.networking.hostName}.easytier = {
    ipv4 = "10.0.0.12/24";
    ipv6 = "fdfe:dcba:9877::c/64";
  };
  time.timeZone = "Europe/Amsterdam";
  # BEGIN disko-config.nix
  disko.devices.disk.main.device = "/dev/disk/by-id/scsi-3605bebff406146c8980d2e88c6762c74";
  # END disko-config.nix
}
