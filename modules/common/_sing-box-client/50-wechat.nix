# Wechat (International)
{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  realIpPri,
  sniffPri,
  mkFakeIpRules,
  ...
}:
let
  out = "WeChat";
  cn_override_rules = [ (import ./_wechat.nix) ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules cn_override_rules); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
          // {
            tag = out;
            detour = out;
          }
        );
        rules = lib.mkOrder realIpPri (mylib.mkSbRules true out cn_override_rules);
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "HongKong";
    }
  );
  route.rules = lib.mkOrder sniffPri (mylib.mkSbRules false out cn_override_rules);
}
