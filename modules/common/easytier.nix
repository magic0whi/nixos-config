{
  mySecrets,
  mylib,
  config,
  const,
  lib,
  pkgs,
  ...
}:
let
  hostname = config.networking.hostName;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
in
{
  sops =
    let
      mkRestartUnits = lib.optionalAttrs (!isDarwin) {
        restartUnits = map (name: "easytier-${name}.service") (builtins.attrNames config.services.easytier.instances);
      };
    in
    {
      secrets.easytier_network_secret = lib.mkMerge [
        { sopsFile = mySecrets.services."easytier.sops.yaml"; }
        mkRestartUnits
      ];
      templates."easytier.env" = lib.mkMerge [
        mkRestartUnits
        { content = mylib.toEnv { ET_NETWORK_SECRET = config.sops.placeholder.easytier_network_secret; }; }
      ];
    };
  services.easytier = {
    enable = true;
    allowSystemForward = true;
    instances.main = {
      environmentFiles = [ config.sops.templates."easytier.env".path ];
      # easytier-core sets up logging from CLI/env only; a TOML `[console_logger]` is
      # ignored. The default (`info`) logs every connection attempt
      extraArgs = [
        "--console-log-level"
        "warn"
      ];
      settings = {
        network_name = const.domain;
        ipv4 = config.vars.hostAddrs.${hostname}.easytier.ipv4;
        inherit hostname;
        peers = map (i: "udp://${lib.toLower i}.${const.cloudDomain}") const.networking.cloudNodes;
        listeners = [
          "tcp://0.0.0.0:11010"
          "udp://0.0.0.0:11010"
          "wg://0.0.0.0:11011"
          "quic://0.0.0.0:11012"
          "ws://0.0.0.0:11011/"
          "wss://0.0.0.0:11012/"
          "faketcp://0.0.0.0:11013"
        ];
      };
      extraSettings = {
        ipv6 = config.vars.hostAddrs.${config.networking.hostName}.easytier.ipv6;
        flags = lib.mkMerge [
          {
            # accept_dns = true; # Enable Magic DNS, conflict with my "50-overlay-dns"
            # tld_dns_zone = const.domain; # Comment-out as it override my custom DNS route
            # Ref: https://easytier.cn/en/guide/network/host-public-server.html#disable-forwarding
            relay_network_whitelist = ""; # Disable forwarding for other networks
            relay_all_peer_rpc = true; # Help others hole punching
          }
          (lib.mkIf (!isDarwin) { dev_name = "et-main"; })
        ];
        # E2EE, so a node can pick its own `encryption_algorithm` (e.g. chacha20 on VF2).
        # The X25519 keypair is generated at start.
        # NOTE: All peers must agree; a secure-mode node rejects a non-secure one
        secure_mode.enabled = true;
        stun_servers = [ "txt:stun.easytier.cn" ] ++ const.networking.stunServers.udp;
        tcp_stun_servers = [ "txt:stun-tcp.easytier.cn" ] ++ const.networking.stunServers.tcp;
        stun_servers_v6 = [ "txt:stun-v6.easytier.cn" ] ++ const.networking.stunServers.udpV6;
      };
    };
  };

  networking = lib.mkIf (!isDarwin) {
    firewall = {
      extraInputRules = ''
        iifname "${config.services.easytier.instances.main.extraSettings.flags.dev_name}" ip daddr 100.100.100.101 accept
      '';
      allowedTCPPortRanges = lib.singleton {
        from = 11010;
        to = 11013;
      };
      allowedUDPPortRanges = lib.singleton {
        from = 11010;
        to = 11012;
      };
    };
  };
}
