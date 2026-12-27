{
  mySecrets,
  config,
  lib,
  mylib,
  pkgs,
  const,
  ...
}:
let
  hostname = config.networking.hostName;
  sub = "${hostname}.sb";
  cn_exempt = {
    # Overseas endpoints under geosite-cn domains
    domains = map (rule: rule // { invert = true; }) (
      map (name: import (mylib.relToRoot "modules/common/_sing-box-client/_${name}.nix")) [
        "alipayhk"
        "bankhk"
        "cybersecurity"
        "okx"
        "wechat"
      ]
      ++ [ { rule_set = map (name: "geosite-${name}") cn_exempt.rule_sets; } ]
    );
    # rule-sets that has domains overlaped by geosite-cn
    rule_sets = [
      "alibaba@!cn"
      "apple"
      "binance"
      "bing"
      "boc@!cn"
      "category-games"
      "category-speedtest"
      "ccb@!cn"
      "citic@!cn"
      "cloudflare"
      "ctrip@!cn"
      "ebay"
      "gfw"
      "google"
      "hketgroup"
      "hsbc"
      "icbc@!cn"
      "meta"
      "microsoft"
      "oracle"
      "paypal"
    ];
  };

  ports = {
    sb = 443;
    traefik = 8443;
  };
in
{
  # The API must not sit behind Authelia forward-auth: native gRPC clients would receive the login redirect instead of
  # a gRPC status. Its `secret` (Bearer token) is the only credential.
  vars.hostAddrs.${hostname}.easytier.subdomains = lib.mkIf config.services.traefik.enable {
    A = [ sub ];
    AAAA = [ sub ];
  };

  networking.firewall =
    let
      _ports = builtins.attrValues ports;
    in
    {
      allowedTCPPorts = _ports;
      allowedUDPPorts = _ports; # QUIC
    };

  sops.secrets =
    let
      restartUnits = [ "sing-box.service" ];
      sopsFile = mySecrets.services."sing-box.sops.yaml";
    in
    {
      sing-box_anytls_password = { inherit restartUnits sopsFile; };
      sing-box_api_secret = { inherit restartUnits sopsFile; };
      # Shared with ddclient (Cloudflare "Edit zone DNS" token), used for ACME DNS-01
      ddclient_cloudflare_password = {
        inherit restartUnits;
        sopsFile = mySecrets.Cloud."ddclient.sops.yaml";
      };
    };
  services.sing-box = {
    enable = true;
    settings = {
      log = {
        level = "fatal";
        timestamp = false;
      };
      experimental.cache_file.enabled = true; # Keep downloaded rule-sets across restarts
      dns = {
        strategy = "ipv4_only";
        servers = lib.singleton {
          tag = "Default";
          type = "tls";
          server = "8.8.8.8";
        };
        rules = [
          # Refuse China domains outright, without querying upstream
          {
            action = "reject";
            # Keep replying REFUSED instead of switching to drop after 50 triggers in 30s, which would make clients hang
            # until timeout instead of failing fast
            no_drop = true;
            type = "logical";
            mode = "and";
            rules = [ { rule_set = [ "geosite-cn" ]; } ] ++ cn_exempt.domains;
          }
          {
            action = "evaluate";
            server = "Default";
          }
          {
            action = "reject";
            no_drop = true;
            match_response = true;
            rule_set = [ "geoip-cn" ];
          }
          # Return the evaluated response, instead of falling through to `dns.final`, which would query again
          { action = "respond"; }
        ];
      };
      certificate_providers = lib.singleton {
        tag = "ACME";
        type = "acme";
        # Per-node domain, since shared wildcard would hit the Let's Encrypt duplicate certificate rate limit (5 per
        # week) when all nodes request it
        domain = [ "${hostname}.${const.cloudDomain}" ];
        data_directory = "/var/lib/sing-box/acme"; # StateDirectory, persisted by impermanence
        inherit (const) email;
        dns01_challenge = {
          provider = "cloudflare";
          api_token._secret = config.sops.secrets.ddclient_cloudflare_password.path;
        };
      };
      inbounds = lib.singleton {
        type = "naive";
        listen = "::";
        listen_port = ports.sb;
        # network = "tcp"; # tcp for HTTP/2, udp for QUIC, leave empty for both
        users = lib.singleton {
          username = "proteus";
          password._secret = config.sops.secrets.sing-box_anytls_password.path;
        };
        tls = {
          enabled = true;
          certificate_provider = "ACME";
        };
      };
      services = lib.singleton {
        type = "api";
        inherit (const.sb.api) listen;
        listen_port = const.sb.api.port;
        secret._secret = config.sops.secrets.sing-box_api_secret.path;
        dashboard = pkgs.sing-box-dashboard;
      };
      outbounds = lib.singleton {
        tag = "Direct";
        type = "direct";
      };
      http_clients = lib.singleton { tag = "Default"; };
      route = {
        # NOTE: domain match and resolve aciton required FakeIP mode on client
        rules = [
          {
            action = "reject";
            method = "drop";
            invert = true;
            rule_set_ip_cidr_match_source = true; # Make ip_cidr in rule-sets match the source IP.
            rule_set = [
              "asn-china-mobile-as56046"
              "asn-china-telecom-as4134"
              "asn-china-telecom-as140292"
              "asn-china-telecom-as4812"
            ];
          }
          # Block China domains
          {
            action = "reject";
            type = "logical";
            mode = "and";
            rules = [ { rule_set = [ "geosite-cn" ]; } ] ++ cn_exempt.domains;
          }
          # Block direct IP requests towards China IPs
          {
            action = "reject";
            rule_set = [ "geoip-cn" ];
          }
          # Clients send domains, no DNS queries, so use resolve action here instead of hijack-dns
          { action = "resolve"; }
        ];
        rule_set =
          let
            inherit (const.sb.ruleSetCfg) urlPrefix defaultCfg;
          in
          map (rule_set: defaultCfg // rule_set // { http_client = "Default"; }) (
            [
              {
                tag = "asn-china-mobile-as56046";
                url = "${urlPrefix}/asn/AS56046.srs";
              }
              {
                tag = "asn-china-telecom-as4134";
                url = "${urlPrefix}/asn/AS4134.srs";
              }
              {
                tag = "asn-china-telecom-as140292";
                url = "${urlPrefix}/asn/AS140292.srs";
              }
              {
                tag = "asn-china-telecom-as4812";
                url = "${urlPrefix}/asn/AS4812.srs";
              }
              {
                tag = "geosite-cn";
                url = "${urlPrefix}/geo/geosite/cn.srs";
              }
              {
                tag = "geoip-cn";
                url = "${urlPrefix}/geo/geoip/cn.srs";
              }
            ]
            ++ map (name: {
              tag = "geosite-${name}";
              url = "${urlPrefix}/geo/geosite/${name}.srs";
            }) cn_exempt.rule_sets
          );
      };
    };
  };

  # NOTE: Tried TCP passthrough, but sing-box doesn't support the PROXY protocol, so it can't see the real source IP
  # behind Traefik. Also tried dynamicConfigFile, but it overrides all existing settings under dynamicConfigOptions
  services.traefik = lib.mkIf config.services.traefik.enable {
    # staticConfigOptions.log.level = "DEBUG";
    staticConfigOptions.entryPoints.websecure.address = ":${toString ports.traefik}";
    dynamicConfigOptions.http = {
      # `application/grpc-web*` must not match the gRPC router, hence `[;+]|$` instead of a plain prefix.
      routers = {
        sb = {
          rule = "Host(`${sub}.${const.domain}`)";
          entryPoints = [ "websecure" ];
          priority = 1;
          service = "sb";
          tls = { };
        };
        sb-grpc = {
          rule = "Host(`${sub}.${const.domain}`) && HeaderRegexp(`Content-Type`, `^application/grpc([;+]|$)`)";
          entryPoints = [ "websecure" ];
          priority = 2; # Higher priority
          service = "sb-grpc";
          tls = { };
        };
      };
      services =
        let
          addr = with const.sb.api; "${listen}:${toString port}";
        in
        {
          sb.loadBalancer.servers = [ { url = "http://${addr}"; } ];
          sb-grpc.loadBalancer.servers = [ { url = "h2c://${addr}"; } ];
        };
    };
  };
}
