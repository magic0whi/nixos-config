# NOTE: The Binance app uses a dynamic anti-censorship / DDR (Dynamic Domain Resolution, HTTPDNS)
# mechanism to evade blocks:
# it fetches `dynamic-config.jwt.json` from `d3sknckuh1o9tg.cloudfront.net`, which distributes
# rotating raw CN IPs (`ddr.A` HTTPDNS, `ddrDefault` fallbacks, and CN-accelerated `*.bsappapi.cc`
# endpoints). Because those connections use raw CN IP literals, they bypass FakeIP and match
# `geoip-cn`
#
# Inspect the live config JWT:
#   curl -sS https://d3sknckuh1o9tg.cloudfront.net/bapi/composite/v3/public/common/config/app/dynamic-config.jwt.json \
#   | jq -r '.data | split(".")[1] | gsub("-"; "+") | gsub("_"; "/") | . + ("=" * ((4 - (length % 4)) % 4))' \
#   | base64 -d \
#   | jq | less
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
  out = "Binance";
  rules = [
    { domain = "d3sknckuh1o9tg.cloudfront.net"; } # Binance client-domain-config S3 bucket
    { rule_set = "geosite-binance"; }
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
      default = "Default";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-binance";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/binance.srs";
      }
    );
  };
}
