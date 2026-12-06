{
  config,
  const,
  lib,
  pkgs,
  ...
}:
{
  services.tor = {
    enable = true;
    client.enable = true;
    openFirewall = true;
    settings =
      let
        ice_servers = lib.concatMapStringsSep "," (h: "stun:${h}:3478") const.networking.stunServers.udp;
      in
      {
        # ExitNodes = "{CN}";
        ExitPolicy = [ "accept *:*" ];
        AvoidDiskWrites = 1;
        HardwareAccel = 1;
        UseBridges = true;
        ClientTransportPlugin = "snowflake exec ${pkgs.snowflake}/bin/client -url https://snowflake-broker.azureedge.net/ -front ajax.aspnetcdn.com -ice ${ice_servers} utls-imitate=hellorandomizedalpn -log /tmp/snowflake-client.log";
        Bridge = [
          "snowflake 192.0.2.3:80 2B280B23E1107BB62ABFC40DDCC8824814F80A72 fingerprint=2B280B23E1107BB62ABFC40DDCC8824814F80A72 url=https://1098762253.rsc.cdn77.org/ fronts=www.cdn77.com,www.phpmyadmin.net ice=${ice_servers} utls-imitate=hellorandomizedalpn"
          "snowflake 192.0.2.4:80 8838024498816A039FCBBAB14E6F40A0843051FA fingerprint=8838024498816A039FCBBAB14E6F40A0843051FA url=https://1098762253.rsc.cdn77.org/ fronts=www.cdn77.com,www.phpmyadmin.net ice=${ice_servers} utls-imitate=hellorandomizedalpn"
        ];
      };
  };
  ## START i2pd.nix
  # Ref: https://i2pd.readthedocs.io/en/latest/user-guide/configuration/
  networking.firewall.allowedTCPPorts = [ config.services.i2pd.settings.port ];
  services.i2pd = {
    enable = true;
    settings = {
      port = 11451;
      upnp.enabled = true;
      ipv6 = true;
      reseed = {
        verify = true;
        urls = [
          "https://reseed.i2p-projekt.de/"
          "https://i2p.mooo.com/netDb/"
          "https://netdb.i2p2.no/"
        ];
        proxy = "socks://127.0.0.1:2080";
      };
      # Web console
      http = {
        enabled = true;
        address = "127.0.0.1";
        port = 7070;
        auth = false;
        user = "i2pd";
        pass = "i2pd";
      };
      httpproxy = {
        enabled = false;
        address = "127.0.0.1";
        port = 4444;
        keys = "httpproxy-keys.dat";
      };
      socksproxy = {
        enabled = true;
        address = "127.0.0.1";
        port = 4447;
        keys = "socksproxy-keys.dat";
        outproxy = "127.0.0.1";
        outproxyport = 4444;
        "outproxy.enabled" = false;
      };
      sam = {
        enabled = true;
        address = "127.0.0.1";
        port = 7656;
      };
    };
  };
  ## END i2pd.nix
}
