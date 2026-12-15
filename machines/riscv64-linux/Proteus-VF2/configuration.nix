{ config, ... }:
{
  vars.hostAddrs.${config.networking.hostName} = {
    easytier = {
      ipv4 = "10.0.0.11/24";
      ipv6 = "fdfe:dcba:9877::11/64";
    };
    wire = {
      regHost = false;
      ipv4 = "192.168.1.26";
    };
  };
  boot.loader.systemd-boot.enable = false;
}
