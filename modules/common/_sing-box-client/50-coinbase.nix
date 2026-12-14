{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  fakeIpPri,
  sniffPri,
  ...
}:
let

  out = "Coinbase";
  rules = [
    {
      domain = "statements-report-persistent-production.s3.amazonaws.com"; # Coinbase statements/reports S3 bucket
      domain_suffix = [
        "cb-device-intelligence.com" # Coinbase: device fingerprinting / fraud scoring
        "coinbase.com"
        "wallet.elephant-blue.org"
      ];
    }
    { rule_set = [ "geosite-deribit" ]; }
  ];
in
{
  dns = lib.mkIf (!isFakeIP) {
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
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = map (rule_set: ruleSetCfg.defaultCfg // rule_set) [
      {
        tag = "geosite-deribit";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/deribit.srs";
      }
    ];
  };
}
