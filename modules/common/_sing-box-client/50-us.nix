{
  isFakeIP,
  lib,
  mylib,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let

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
  dns.rules =
    if isFakeIP then
      lib.mkOrder realIpPri (mkFakeIpRules rules)
    else
      lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
  route.rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
}
