{
  mySecrets,
  config,
  lib,
  mylib,
  const,
  pkgs,
  ...
}:
let
  not_darwin = !pkgs.stdenv.hostPlatform.isDarwin;
in
{
  sops.secrets =
    let
      sopsFile = mySecrets.services."sing-box.sops.yaml";
    in
    # Add conditional restartUnits to the secrets
    builtins.mapAttrs
      (
        _: secretCfg:
        lib.mkMerge [
          secretCfg
          ((lib.optionalAttrs not_darwin) { restartUnits = [ "sing-box.service" ]; })
        ]
      )
      {
        # "sing-box_config.json" = {
        #   sopsFile = mySecrets."sing-box_config.json.sops";
        #   format = "binary";
        # };
        sing-box_anytls_password = { inherit sopsFile; };
        sing-box_api_secret = { inherit sopsFile; };
      }
    // {
      sing-box_socks5_password = { inherit sopsFile; };
    };

  services = lib.mkMerge [
    {
      sing-box = {
        enable = true;
        # Full config.json encryption, to ease the debugging
        # settings = {
        #   _secret = config.sops.secrets."sing-box_config.json".path;
        #   quote = false;
        # };

        settings = import ./_sing-box-client {
          inherit
            config
            lib
            mylib
            const
            mySecrets
            pkgs
            ;
        };
      };
    }
    (lib.optionalAttrs not_darwin {
      networkd-dispatcher = {
        enable = true;
        rules.restart-sing-box = {
          onState = [ "routable" ];
          # Ref: https://manpages.debian.org/testing/networkd-dispatcher/networkd-dispatcher.8.en.html
          script = ''
            # shellcheck disable=SC2154
            if [[ $IFACE == "${
              config.vars.hostAddrs.${config.networking.hostName}.wire.name
            }" && $AdministrativeState == "configured" ]]; then
              echo "Restarting sing-box ..."
              systemctl restart sing-box.service
            fi
            exit 0
          '';
        };
      };
    })
  ];

  networking = lib.mkMerge [
    {
      firewall = {
        trustedInterfaces = lib.singleton (
          (lib.findFirst (inbound: inbound.type == "tun") { } (config.services.sing-box.settings.inbounds or [ ])).interface_name
            or "sing0"
        );
        # sing-box's auto_redirect installs a nat prerouting rule that redirects intercepted packets to a local
        # listener port. Redirect is DNAT to this host's own address, so the routing decision that follows sends the
        # packet to the input hook instead of forward -- where networking.firewall's `policy drop` kills it silently
        # (no RST, so clients hang until they time out).
        #
        # Matching on `ct status dnat` accepts exactly those packets: conntrack sets the dnat flag only for connections
        # one of sing-box's nat chains rewrote, so nothing off-box can forge it.
        #
        # NOTE: do not narrow this to `tcp dport 42403`. sing-box randomly chooses the auto_redirect listener port at
        # startup; hardcoding it breaks on restart, and breaks quietly, because DNS keeps working while others dies.
        extraInputRules = ''ct status dnat accept comment "Accept traffic redirected by sing-box auto_redirect"'';
      };
    }

    # sing-box's auto_redirect `dns_mode = "hijack"` DNATs port 53 from every source in @inet4_local_address_set,
    # which includes the podman bridge subnets. Breaking all inter-container service discovery.
    (lib.optionalAttrs (not_darwin && (config.virtualisation.podman.enable or false)) {
      nftables.tables."sing-box-podman-dns-bypass" = {
        family = "inet";
        content = ''
          chain prerouting {
            type nat hook prerouting priority dstnat + 1; policy accept;
            iifname "podman*" ip daddr { 10.88.0.0/16, 10.89.0.0/16 } meta l4proto { tcp, udp } th dport 53 ct mark set ct mark | 0x00000223
          }
        '';
      };
    })
    # sing-box hijacks DNS queries to the custom NS (BIND on 10.0.0.3:53) from both et-main peers (prerouting)
    # and the local host when a peer runs sing-box itself (output).
    (lib.optionalAttrs (not_darwin && (config.services.easytier.enable or false)) {
      nftables.tables."sing-box-easytier-dns-bypass" = {
        family = "inet";
        content = ''
          chain prerouting {
            type nat hook prerouting priority dstnat + 1; policy accept;
            iifname "et-main" ip daddr 10.0.0.0/24 meta l4proto { tcp, udp } th dport 53 ct mark set ct mark | 0x00000223
            iifname "et-main" ip6 daddr fdfe:dcba:9877::/64 meta l4proto { tcp, udp } th dport 53 ct mark set ct mark | 0x00000223
          }
          chain output {
            type nat hook output priority mangle + 1; policy accept;
            ip daddr 10.0.0.0/24 meta l4proto { tcp, udp } th dport 53 ct mark set ct mark | 0x00000223
            ip6 daddr fdfe:dcba:9877::/64 meta l4proto { tcp, udp } th dport 53 ct mark set ct mark | 0x00000223
          }
        '';
      };
    })
  ];
}
