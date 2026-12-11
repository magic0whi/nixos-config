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
        "altstore.io" # Slow
        "redteago.com" # Restricted
        "sheerid.com"
        "shuzijumin.com"
        "tampermonkey.net" # TLS reset in CN
        "nsa.gov" # 403 CN IP
        "dreamfree.spac"
        "priceai.cc"

        "braze-images.com" # Braze: in-app message image CDN

        # AWS CDN
        "cloudfront.com"
        "cloudfront.net"

        "cachix.org"
        "backpack.exchange" # TLS reset in CN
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
              rule_set = [
                "asn-amazon-as16509"
                "geoip-telegram"
              ];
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
          tag = "asn-amazon-as16509";
          url = "${urlPrefix}/asn/AS16509.srs";
        }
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
