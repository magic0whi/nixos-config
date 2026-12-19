{
  lib,
  mylib,
  realIpPri,
  noSniffPri,
  sniffPri,
  ...
}:
let

  out = "Direct";
  rules = lib.singleton {
    domain_suffix = [ "easytier.cn" ]; # `public.easytier.cn`, `stun*.easytier.cn`, `stun-heyuan-v6.easytier.cn`
  };
in
{
  dns.rules = lib.mkOrder realIpPri (mylib.mkSbRules true out rules);
  route.rules = lib.mkMerge [
    (lib.mkOrder noSniffPri (
      # NOTE: `bypass` needs auto_redirect's pre-match, so keep it BEFORE the sniff rule, which stops pre-match for TCP
      # NOTE: sing-box falls back to `outbound` when not auto-redirected
      mylib.mkSbRules' false
        {
          action = "bypass";
          outbound = out;
        }
        [
          { port_range = "11010:11013"; }
          { ip_cidr = [ "10.0.0.0/24" ]; }
          {
            process_name = [
              "easytier-core"
              "easytier-cli"
            ];
          }
        ]
    ))
    (lib.mkOrder sniffPri (mylib.mkSbRules false out rules))
  ];
}
