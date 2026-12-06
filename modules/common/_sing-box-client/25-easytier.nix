{
  const,
  lib,
  mylib,
  ...
}:
let
  pri = 0.25;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "Direct";
  rules = lib.singleton {
    domain_suffix = [ "easytier.cn" ]; # `public.easytier.cn`, `stun*.easytier.cn`, `stun-heyuan-v6.easytier.cn`
  };
in
{
  dns.rules = lib.mkOrder realip_pri (mylib.mkSbRules true out rules);
  route.rules =
    let
      mkSbRules = mylib.mkSbRules false;
    in
    lib.mkMerge [
      (lib.mkOrder no_sniff_pri (
        mkSbRules out [
          {
            # NOTE: `bypass` needs auto_redirect's pre-match, so keep it before the sniff rule, which stops pre-match for TCP
            # NOTE: sing-box will fallback to outbound if not auto-redirected
            action = "bypass";
            port_range = "11010:11013";
          }
          { ip_cidr = [ "10.0.0.0/24" ]; }
          {
            process_name = [
              "easytier-core"
              "easytier-cli"
            ];
          }
        ]
      ))

      (lib.mkOrder sniff_pri (mkSbRules out rules))
    ];
}
