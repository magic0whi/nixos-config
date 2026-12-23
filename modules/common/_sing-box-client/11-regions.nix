{
  dnsServerCfg,
  isFakeIP ? false,
  lib,
  pri,
  ...
}:
let
  out_pri = pri * 2000;
  _outbounds = [
    {
      tag = "HongKong";
      type = "selector";
      outbounds = [ "Proteus-NixOS-6" ];
    }
    {
      tag = "UnitedKingdom";
      type = "selector";
      outbounds = [ "Proteus-NixOS-5" ];
    }
    {
      tag = "UnitedStates";
      type = "selector";
      outbounds = [
        "Proteus-NixOS-0"
        "Proteus-NixOS-1"
        "Proteus-NixOS-2"
      ];
    }
    # {
    #   tag = "Taiwan";
    #   type = "selector";
    #   outbounds = [ "Block" ];
    # }
    # {
    #   tag = "Singapore";
    #   type = "selector";
    #   outbounds = [ "Block" ];
    # }
    {
      tag = "Japan";
      type = "selector";
      outbounds = [ "Proteus-NixOS-4" ];
    }
    {
      tag = "Germany";
      type = "selector";
      outbounds = [
        "Proteus-NixOS-3"
        "Proteus-NixOS-7"
      ];
    }
    # {
    #   tag = "Others";
    #   type = "selector";
    #   outbounds = [
    #     # "Socks5"
    #   ];
    # }
  ];
in
{
  dns.servers = lib.mkIf (!isFakeIP) (
    lib.mkOrder out_pri (
      map (
        tag:
        dnsServerCfg.default
        // {
          inherit tag;
          detour = tag;
        }
      ) (map (outbound: outbound.tag) _outbounds)
    )
  );
  outbounds = lib.mkOrder out_pri _outbounds;
}
