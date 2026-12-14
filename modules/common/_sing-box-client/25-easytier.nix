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
  route.rules =
    let
      mkSbRules = mylib.mkSbRules false;
    in
    lib.mkMerge [
      (lib.mkOrder noSniffPri (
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

      (lib.mkOrder sniffPri (mkSbRules out rules))
    ];
}
