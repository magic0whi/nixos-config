{
  const,
  isFakeIP,
  lib,
  mylib,
  ...
}:
let
  pri = 0.50;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "UnitedStates";
  rules = lib.singleton {
    # RedPocket support chat and its marketing widgets
    domain = [
      "fast.a.klaviyo.com"
      "js.hs-scripts.com"
      "js.hsforms.net"
      "js.hubspot.com"
      "static-forms.klaviyo.com"
      "static.klaviyo.com"
    ];
    domain_suffix = [
      "t-mobile.com"
      "connectbyt-mobile.com"
      "redpocket.com"

      # RedPocket support chat
      "helpgenius.ai"
      "livechat-files.com"
      "livechatinc.com"
    ];
  };
in
{
  dns.rules = lib.mkIf (!isFakeIP) (lib.mkOrder fakeip_pri (mylib.mkSbRules true out rules));
  route.rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out rules);
}
