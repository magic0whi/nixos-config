args@{
  mySecrets,
  lib,
  mylib,
  const,
  config,
  pkgs,
  isDarwin ? pkgs.stdenv.hostPlatform.isDarwin,
  isLinux ? pkgs.stdenv.hostPlatform.isLinux,
  isMobile ? false,
  isServer ? false,
  isRouter ? false,
  isFakeIP ? true,
  ...
}:
let
  # domestic_dns = "dns.alidns.com";
  domestic_dns = "sm2.doh.pub";

  shared_cfg = {
    selectorCfg = {
      type = "selector";
      outbounds = [
        "Direct"
        "Default"
        "Auto"
        "Block"
      ]
      # Regions
      ++ (map (outbound: outbound.tag)
        (import ./11-regions.nix {
          dnsServerCfg = null;
          inherit lib;
          pri = 114514;
        }).outbounds.content
      );
    };
    dnsServerCfg = {
      default = {
        server = "8.8.8.8";
        # NOTE: Prefer DoH over DoT here:
        # 1. 8.8.8.8:853 omits RFC 7828 EDNS0 TCP Keepalive, so sing-box's DoT multiplexer expires idle connections
        #    after 10s (re-paying the ~300ms naive + TLS handshake), whereas HTTP/2 stays warm for minutes.
        # 2. DoH negotiates h2 via ALPN on the first connection without DoT's extra reuse-probe connection, and
        #    isolates query timeouts per stream.
        type = "https";
      };
      direct = {
        server = domestic_dns;
        type = "https";
        domain_resolver = "Bootstrap";
      };
    };
  };

  http_client = const.sb.ruleSetCfg.defaultCfg.http_client;

  inherit (config.sops) secrets;
in
lib.mkMerge (
  [
    (lib.mkIf (isMobile && isLinux) {
      certificate.certificate = [ (builtins.readFile mySecrets.www."proteus_ca.pub.pem") ];
    })
    {
      log = {
        level = "fatal";
        timestamp = false;
      };
      dns = {
        final = if isRouter then "Direct" else "Default";
        # Let real-IP connections without SNI (e.g. SSH to proxy nodes) still match domain rules
        # Disabled due to CNAME leak: the mapped domain is the last CNAME target, not the queried name. e.g. OKX's mirror
        # `web3.gihiji.com` CNAMEs to `web3.gihiji.com.eo.dnse4.com` (in geosite-cn), so the flow skips the OKX rule and
        # goes Direct
        # reverse_mapping = isRouter;
        servers = lib.mkOrder (0.1 * 2000) (
          lib.optional isFakeIP {
            tag = "FakeIP";
            type = "fakeip";
            inet4_range = "198.18.0.0/15";
            inet6_range = "2001:0002::/48";
          }
          ++ [
            {
              tag = "Bootstrap";
              type = "udp";
              server = "223.5.5.5";
            }

            (shared_cfg.dnsServerCfg.direct // { tag = "Direct"; })

            (
              shared_cfg.dnsServerCfg.default
              // {
                tag = "Default";
                detour = "Default";
              }
            )
          ]
        );
        # The default rule uses the following matching logic:
        # (domain || domain_suffix || domain_keyword || domain_regex || geosite) &&
        # (port || port_range) &&
        # (source_geoip || source_ip_cidr ｜｜ source_ip_is_private) &&
        # (source_port || source_port_range) &&
        # other fields
        # Ref: https://sing-box.sagernet.org/configuration/dns/rule/#default-fields
        # FakeIP; Clash mode
        rules = lib.mkMerge [
          (lib.mkOrder 0 [
            # Short-circuit local-only domains so they never leak to FakeIP or upstream DNS (e.g. PTR, wpad.lan)
            {
              action = "predefined";
              rcode = "NXDOMAIN";
              domain_suffix = [
                "in-addr.arpa"
                "ip6.arpa"
                "home.arpa"
                "lan"
                "local"
              ];
            }
            # Set before FakeIP rule to let global & direct mode get RealIP
            {
              server = "Default";
              clash_mode = "global";
            }
            {
              server = "Direct";
              clash_mode = "direct";
            }
          ])
          # The fake IP is mapped back to the domain before routing, the domain rules in `route.rules` pick the region
          # outbound, and the exit node resolves the domain. This also makes domain matching on server side possible.
          (lib.optionals isFakeIP (lib.mkOrder const.sb.dnsFakeIpPri const.sb.fakeIpCfg))
        ];
      };
      experimental.cache_file = {
        enabled = true; # Keep downloaded rule-sets across restarts
        store_fakeip = isFakeIP; # Keep FakeIP mapping across restart
        store_dns = true;
      };
      services = lib.singleton {
        type = "api";
        inherit (const.sb.api) listen;
        listen_port = const.sb.api.port;
        secret._secret = secrets.sing-box_api_secret.path;
        dashboard =
          if isMobile then
            {
              enabled = true;
              inherit http_client;
            }
          else
            pkgs.sing-box-dashboard;
      };
      inbounds = [
        {
          listen = if isRouter then "0.0.0.0" else "127.0.0.1";
          listen_port = 2080;
          tag = "Mixed";
          type = "mixed";
          users = lib.singleton {
            username = const.username;
            password._secret = secrets.sing-box_socks5_password.path;
          };
        }
        (lib.mkMerge [
          # darwin only allow naming of the form "utun*"
          (lib.mkIf (!isDarwin) { interface_name = "sing0"; })
          (lib.mkIf isLinux {
            auto_redirect = true;
            # Default marks 0x2022..0x2024 set bit 0x2000, colliding with Podman
            # netavark's `meta mark & 0x2000 == 0x2000 masquerade` rule and SNATing
            # all forwarded LAN UDP/DNS traffic onto sing0's own IP
            auto_redirect_input_mark = "0x0222";
            auto_redirect_output_mark = "0x0223";
            auto_redirect_reset_mark = "0x0224";
            # With auto_redirect handling TCP in kernel sockets, sing0 only carries
            # UDP/ICMP; gvisor + mtu < 49152 enables IFF_VNET_HDR and 128-packet BatchRead
            # Default: 4064 on Apple Network Extension, 9000 on Android; 65535 on Linux, macOS CLI, and Windows
            mtu = 9000;
          })
          (lib.mkIf (!isMobile) {
            # sing-box will automatically bypass local NIC addresses to nftables with @inet4_local_address_set and
            # @inet6_local_address_set address set. NOTE: automatically added rules don't bypass DNS hijack
            # Also note: these only exclude the target IP CIDR, if you add libvirt's net, DNS queries sent from VMs
            # would still be hijacked by sing-box
            route_exclude_address = [
              # I have custom NS setup, so I still need to specify here to prevent sing-box hijack my NS queries
              "10.0.0.0/24"
              "fdfe:dcba:9877::/64"
            ]
            # Don't hijack DNS query to local NS
            ++ (
              let
                hostAddrs = config.vars.hostAddrs.${config.networking.hostName};
              in
              lib.optionals (hostAddrs ? wire) (with hostAddrs.wire; lib.optional hasIpv4 ipv4 ++ lib.optional hasIpv6 ipv6)
            )
            # Don't hijack container DNS (aardvark-dns) or host-gateway traffic when podman is enabled
            ++ lib.optionals (config.virtualisation.podman.enable or false) [
              "10.88.0.0/16"
              "10.89.0.0/16"
            ];
          })
          # Bypass CN IPs in kernel nftables when 53-cn.nix (!isRouter) is enabled; DNS hijack runs earlier in the chain
          (lib.mkIf (isLinux && !isMobile && !isRouter) { route_exclude_address_set = [ "geoip-cn" ]; })
          # FakeIP-only mode
          (lib.mkIf (isServer && isFakeIP) {
            route_address =
              let
                fakeip_server = lib.findFirst (server: server.type == "fakeip") { } config.services.sing-box.settings.dns.servers;
              in
              [
                fakeip_server.inet4_range
                fakeip_server.inet6_range
              ];
          })
          (
            let
              service_uid =
                enabled: user:
                let
                  uid = config.users.users.${user}.uid or null;
                in
                lib.optional (enabled && uid != null) uid;
              uids = lib.optionals (isLinux && !isMobile) (
                with config.services;
                (service_uid (aria2.enable) "aria2")
                ++ (service_uid (tor.enable) "tor")
                ++ (service_uid (syncthing.enable) (config.services.syncthing.user))
                # i2pd uses DynamicUser = true (no static UID); bypassed via action = "bypass" in 25-direct.nix
                ++ (service_uid (monero.enable) "monero")
              );
            in
            lib.mkIf (uids != [ ]) { exclude_uid = uids; }
          )
          {
            tag = "Tun";
            type = "tun";
            address = [
              "172.31.255.253/30"
              "fdfe:dcba:9876::1/126"
            ];
            stack = if isLinux then "gvisor" else "mixed";
            auto_route = true;
            # strict_route = true;

            # One UDP NAT mapping per (source, destination IP) instead of per source. Phones behind a NAT router on
            # different carriers can all reach the gateway as e.g. 192.168.1.22:4500, so with the default
            # `endpoint_independent` their VoWiFi (IPsec NAT-T) sessions to different ePDGs share a mapping and only one
            # stays up. Cost: STUN sees a per-destination port, so UDP hole punching from LAN devices relays more often
            udp_mapping = if isRouter then "address_dependent" else "endpoint_independent";
          }
        ])
      ];
      outbounds = lib.mkOrder (0.1 * 2000 - 1) [
        {
          tag = "Direct";
          type = "direct";
          bind_address_no_port = isLinux;
        }
        {
          tag = "Block";
          type = "block";
        }
        (lib.mkMerge [
          (
            shared_cfg.selectorCfg
            // {
              # When `isRouter = false`, `dns.final = "Default"` queries 8.8.8.8:853 via this selector.
              # Selecting `Direct` in China blackholes 8.8.8.8:853, and overflows tun TX queue (FakeIP no response),
              outbounds = lib.subtractLists ([ "Default" ] ++ lib.optional (!isRouter) "Direct") shared_cfg.selectorCfg.outbounds;
            }
          )
          {
            tag = "Default";
            default = "Auto";
          }
        ])
      ];
      http_clients = lib.singleton {
        tag = http_client;
        detour = http_client; # Auto works poor
      };
      route = {
        auto_detect_interface = lib.mkDefault true;
        default_domain_resolver = "Direct";
        final = if isRouter then "Direct" else "Default";
        # The default rule uses the following matching logic:
        # (domain || domain_suffix || domain_keyword || domain_regex || geosite || geoip || ip_cidr || ip_is_private) &&
        # (port || port_range) &&
        # (source_geoip || source_ip_cidr || source_ip_is_private) &&
        # (source_port || source_port_range) &&
        # other fields
        # Ref: https://sing-box.sagernet.org/configuration/route/rule/#default-fields
        #
        # IP/process/port rules go before the sniff rule (`noSniffPri`), domain rules after it (`sniffPri`);
        # DNS hijack comes last
        rules = lib.mkMerge [
          # https://sing-box.sagernet.org/configuration/route/sniff/
          (lib.mkOrder 0 [
            {
              clash_mode = "direct";
              outbound = "Direct";
            }
            {
              clash_mode = "global";
              outbound = "Default";
            }
          ])

          (lib.mkOrder (const.sb.routeSniffPri) (
            lib.singleton {
              action = "sniff";
              inbound = [
                "Tun"
                "Mixed"
              ];
            }
          ))

          (lib.mkOrder (0.99 * 2000) [
            {
              action = "hijack-dns";
              type = "logical";
              mode = "or";
              rules = [
                { port = 53; }
                { protocol = "dns"; }
              ];
            }
          ])
        ];
      };
    }
  ]
  # Separate complex config to modular parts
  # NOTE: `args` only has arguments from what this files being imported
  ++ map (
    file:
    let
      pri = lib.toIntBase10 (builtins.head (builtins.match "([0-9]+)-.*" (baseNameOf file))) / 100.0;
    in
    import file (
      args
      // const.sb
      // shared_cfg
      // {
        inherit
          isDarwin
          isLinux
          isMobile
          isServer
          isRouter
          isFakeIP
          pri
          ;
        realIpPri = pri * const.sb.dnsFakeIpPri;
        fakeIpPri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
        noSniffPri = pri * const.sb.routeSniffPri;
        sniffPri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;
        # Logical rules' top-level can only contain `type` and `mode`, move
        # `query_type` into their sub-rules
        mkFakeIpRules =
          rules:
          map (
            rule:
            if rule.type or null == "logical" && rule ? query_type then
              removeAttrs rule [ "query_type" ] // { rules = rule.rules ++ [ { inherit (rule) query_type; } ]; }
            else
              rule
          ) (builtins.concatMap (cfg: mylib.mkSbRules' true cfg rules) const.sb.fakeIpCfg);
      }
    )
  ) (mylib.scanPath ./.)
)
