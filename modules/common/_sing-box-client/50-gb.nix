{
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let

  out = "UnitedKingdom";
  rules = [
    {
      domain = [
        # Intuit (Credit Karma)
        "cdn.device-intel.a.intuit.com" # Device Intelligence SDK
        "deviceintel-identityra.api.intuit.com" # Identity Risk Assessment API

        "moneyboxassets.blob.core.windows.net"
        "truelayer-client-logos.s3-eu-west-1.amazonaws.com"
      ];
      domain_suffix = [
        # Credit Agency
        "clearscore.com"
        "creditkarma.co.uk"

        "experian.co.uk"
        "experianidentityservice.co.uk"
        "expcdn.co.uk"

        "equifax.co.uk"
        "equifax.com"

        # Banks
        "chase.co.uk"
        "chase.intl"
        "nutmeg.com"

        "monzo.com"
        "monzo-alt.net"

        "nationwide.co.uk"

        "tsb.co.uk"

        "zopa.com"

        # TechFi
        "jaja.co.uk"

        "yondercard.com"
        "yonder.com"

        "zable.co.uk"

        "withplum.com"

        "moneyboxapp.com"

        "chiphq.net"

        "uphold.com"

        ## Brokerages
        # Freetrade
        "freetrade.io"
        "freetrade.app"

        # Wealthify
        "wealthify.com"

        # Remittance Tools
        "remitly.com"
        "remitly.io"
        "remitly-3pjs.com"
        "remit.ly"
        "dqyag3aekzepn.cloudfront.net"

        "skrill.com"
        "skrill.co.uk"
        "paysafe.com" # Paysafe/Skrill KYC & API

        "lemfi.com"
        "lemonade.finance"
        "lemonadefi.app.link"

        "taptapsend.com"

        "westernunion.com"

        "sumup.com"
        "sumup.io"
        "sumup.net"

        # Misc
        "instantbankpay.co" # TrueLayer Instant Bank Pay gateway
        "truelayer.com"
        "yapily.com"

        "thisisbud.com" # Bud: Open Banking data aggregation

        "loqbox.com"

        # Giffgaff / O2 UK VoWiFi (ePDG)
        "mnc010.mcc234.pub.3gppnetwork.org"
      ];
    }
    { rule_set = [ "geosite-squareup" ]; }
  ];
in
{
  dns.rules =
    if isFakeIP then
      lib.mkOrder realIpPri (mkFakeIpRules rules)
    else
      lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) (
        lib.singleton {
          tag = "geosite-squareup";
          url = "${urlPrefix}/geo/geosite/squareup.srs";
        }
      );
  };
}
