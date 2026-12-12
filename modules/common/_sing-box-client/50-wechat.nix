# Wechat (International)
{
  const,
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  ...
}:
let
  pri = 0.50;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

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
    rules = lib.mkOrder realip_pri (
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
  route.rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out cn_override_rules);
}
