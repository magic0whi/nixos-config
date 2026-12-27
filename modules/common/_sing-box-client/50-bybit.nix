{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let
  out = "Bybit";
  rules = [
    {
      domain = [
        "s3.ap-southeast-1.amazonaws.com" # Bybit app path-style S3 bucket. NOTE: other service may use this as well
        # Bybit virtual-hosted S3 buckets (asset files / web; e.g. Bybit EU)
        "prod-asset-file-core-service-541347-ap-southeast-1-yxj0sc.s3.ap-southeast-1.amazonaws.com"
        "prod-usa-fht-web-0145-wu.s3.ap-southeast-1.amazonaws.com"
      ];
      domain_suffix = [
        "byapp.io"
        "bybitx.global"
        "ng-dex.com"
      ];
    }
    {
      type = "logical";
      mode = "and";
      rules = [
        { rule_set = "geosite-bybit"; }
        {
          invert = true;
          domain_suffix = [ "bybit.eu" ];
        }
      ];
    }
  ];
  reject_rules = [
    # Bybit bare-IP bootstrap (hardcoded AWS EC2 IPs in libapp.so, CN=*.byapp.io, no SNI)
    {
      protocol = "tls";
      port = [
        41001
        41002
      ];
    }
    # Bybit dynamic UDP edge accelerator (libdedge.so -> bare Tencent Cloud SG IPs)
    {
      network = "udp";
      port = [
        51051
        51052
      ];
    }
  ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules rules); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.default
          // {
            tag = out;
            detour = out;
          }
        );
        rules = lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Germany";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (
      mylib.mkSbRules' false { action = "reject"; } reject_rules ++ mylib.mkSbRules false out rules
    );
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-bybit";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/bybit.srs";
      }
    );
  };
}
