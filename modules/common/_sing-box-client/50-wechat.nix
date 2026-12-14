# Wechat (International)
{
  const,
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  realIpPri,
  sniffPri,
  ...
}:
let
  out = "WeChat";
  cn_override_rules = [ (import ./_wechat.nix) ];
in
{
  dns = {
    servers = lib.mkIf (!isFakeIP) (
      lib.singleton (
        dnsServerCfg.direct
        // {
          tag = out;
          detour = out;
        }
      )
    );
    rules = lib.mkOrder realIpPri (
      if isFakeIP then
        builtins.concatMap (cfg: mylib.mkSbRules' true cfg cn_override_rules) const.sb.fakeIpCfg
      else
        mylib.mkSbRules true out cn_override_rules
    );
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
