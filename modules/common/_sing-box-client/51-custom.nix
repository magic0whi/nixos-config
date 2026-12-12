{
  const,
  lib,
  mylib,
  dnsServerCfg,
  isFakeIP,
  ruleSetCfg,
  selectorCfg,
  ...
}:
let
  pri = 0.51;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "Custom";
  rules = [
    {
      domain = [
        "cache.nixos.org"
        "ocsp.digicert.com" # CN Akamai edge resets port 80; overseas Cloudflare edge works
        "repology.org"
      ];
      domain_suffix = [
        # Restricted Service
        "redteago.com"
        "shuzijumin.com" # Code 451

        # 403 CN IP
        "nsa.gov"
        "gitguardian.com"

        "braze-images.com" # Braze: in-app message image CDN

        # AWS CDN
        "cloudfront.com"
        "cloudfront.net"

        "cachix.org"
        "numtide.com"
        "backpack.exchange" # TLS reset in CN

        # Domains that use Cloudflare CDN
        "altstore.io"
        "priceai.cc"

        # Domains that use AWS CDN (intermittent blocking)
        "context7.com"
        "devin.ai"
        "openbankingtracker.com"
      ];
    }
    {
      rule_set = [
        "geosite-cloudinary"
        "geosite-ctrip!cn"
        "geosite-gfw"
      ];
    }
  ];
in
{
  dns = lib.mkIf (!isFakeIP) {
    servers = lib.singleton (
      dnsServerCfg.direct
      // {
        tag = out;
        detour = out;
      }
    );
    rules = lib.mkOrder fakeip_pri (mylib.mkSbRules true out rules);
  };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Default";
    }
  );
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder no_sniff_pri (
          mkSbRules out (
            lib.singleton {
              rule_set = [ "geoip-telegram" ];
            }
          )
        ))
        (lib.mkOrder sniff_pri (mkSbRules out rules))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-telegram";
          url = "${urlPrefix}/geo/geoip/telegram.srs";
        }
        {
          tag = "geosite-cloudinary";
          url = "${urlPrefix}/geo/geosite/cloudinary.srs";
        }
        {
          tag = "geosite-ctrip!cn";
          url = "${urlPrefix}/geo/geosite/ctrip@!cn.srs";
        }
        {
          tag = "geosite-gfw";
          url = "${urlPrefix}/geo/geosite/gfw.srs";
        }
      ];
  };
}
