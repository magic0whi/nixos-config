{ config, ... }:
{
  vars.hostAddrs.${config.networking.hostName} = {
    easytier = {
      regHost = true;
      ipv4 = "10.0.0.11/24";
      ipv6 = "fdfe:dcba:9877::11/64";
    };
    wire.ipv4 = "192.168.1.26";
  };

  boot.loader.systemd-boot.enable = false;
}
