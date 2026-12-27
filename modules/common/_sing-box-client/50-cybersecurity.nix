{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  noSniffPri,
  sniffPri,
  ...
}:
let

  out = "Cybersecurity";
  cn_override_rules = [ (import ./_cybersecurity.nix) ]; # Need realIpPri
  rules = [
    {
      # Google STUN: WebRTC ICE probe (overrides geosite-google so STUN IP matches Cybersecurity)
      domain_regex = [ ''^stun[0-9]*\.l\.google\.com$'' ];
      domain_suffix = [
        # Student Verification
        "sheerid.com"

        # Adobe Launch / DTM: tag manager (blocking can break banking portals; e.g. Nationwide)
        "adobedtm.com"

        "approovr.io" # Approovr: mobile app attestation / anti-tamper SDK (e.g. Wealthify)

        # AWS WAF: bot-control challenge / token SDK (e.g. Hugging Face)
        "awswaf.com"

        # Braze: marketing & push SDK (stores IP-derived location)
        "braze.com"
        "braze.eu"

        "cardinalcommerce.com" # Cardinal Commerce (Visa): 3-D Secure card authentication (follows CyberSource)

        # Cisco AppDynamics (e.g. Skrill/ Parsafe)
        "appdynamics.com" # agent CDN
        "eum-appdynamics.com" # app performance monitoring

        # Cookie Information: CMP missing from geosite-consent-management (e.g. Wealthify)
        "cookieinformation.com"

        # CyberSource (Visa): hosted card form + Decision Manager fraud scoring (e.g. Oracle Cloud signup)
        "cybersource.com"

        "datadome.co" # DataDome: bot protection / WAF SDK (e.g. PayPal)
        "dyneti.com" # Dyneti: payment card scan anti-fraud SDK (e.g. PayPal)

        "forter.com" # Forter: fraud prevention & behavioral biometrics (e.g. Binance)

        # FingerprintJS: device fingerprinting API (TURN probes blocked in
        # ads-and-telemetry; e.g. Coinbase, TrueLayer, N26)
        "fpjs.io"
        "openfpcdn.io" # FingerprintJS Pro CDN / monitoring (e.g. N26)

        # Intercom EU CDNs missing from geosite-intercom (e.g. Wealthify)
        "intercomassets.eu"
        "intercomcdn.eu"

        "iterable.com" # Iterable: marketing & push SDK (stores IP-derived location; e.g. SumUp, Plum)

        "jscrambler.com" # Jscrambler: client-side web protection / anti-tamper & fraud telemetry (e.g. Uphold)

        # LaunchDarkly: feature flags (may gate app features, don't block)
        "launchdarkly.com"

        # Medallia: customer feedback surveys & experience analytics
        "medallia.com" # Medallia: customer feedback surveys & experience analytics
        "kampyle.com" # Medallia Digital (Kampyle): in-app feedback SDK (e.g. Nationwide)

        "microblink.com" # Microblink (BlinkID): ID document / KYC verification SDK (e.g. Bybit)

        "omtrdc.net" # Adobe Target / Experience Cloud (e.g. Skrill/Paysafe)

        # Onfido (Entrust) (e.g. Trading212)
        "onfido.app" # KYC / identity verification cross-device handoff
        "onfido.com" # KYC / identity verification SDK & API

        # LexisNexis ThreatMetrix: device fingerprinting & fraud scoring
        # (STUN/TURN probes blocked in ads-and-telemetry; e.g. Credit Karma UK)
        "online-metrix.net"

        "optimizely.com" # Optimizely: feature flags & experiments (may gate app features; e.g. HSBC)

        "oscilar.com" # Oscilar: fraud & risk decisioning platform (e.g. Uphold)

        # Plaid: Open Banking account linking, mostly US (Link SDK and its WebRTC STUN probes on `js.v-plaid.com`
        # UDP 443/3478 and `stun.a.e2.usefoil.com:3479`)
        "plaid.com"
        "usefoil.com" # Plaid Foil: fraud / device intelligence SDK
        "v-plaid.com"

        "recaptcha.net" # Google reCAPTCHA (overrides geosite-google so CAPTCHA IP matches Cybersecurity; e.g. OKX)

        "riskified.com" # Riskified: behavioral fraud scoring / device intelligence (e.g. Coinbase)

        "sardine.ai" # Sardine: device intelligence & fraud scoring (e.g. Yonder)

        "securetheorem.com" # DataTheorem Mobile Protect: mobile threat defense / anti-tamper SDK (e.g. SumUp)

        "siftscience.com" # Sift: device fingerprinting & fraud scoring (cdn.siftscience.com)

        # Split (Harness FME): feature flags (may gate app features, don't block)
        "split.io"

        # Statsig (e.g. N26):
        "statsig.com" # feature flags / experiments (rotating domains, don't block)
        "statsigapi.net" # events + config API
        "statsigcdn.com" # CDN
        "assetsconfigcdn.org" # config (rotating domain)
        "featureassets.org" # initialize (rotating domain)
        "prodregistryv2.org" # event log (rotating domain)
        "beyondwickedmapping.org" # fallback (rotating domain)

        # Visa Token Service: card token lifecycle notifications to wallets / issuer apps
        "vntsnotificationservice.visa.com"

        # BioCatch: behavioral biometrics & bank fraud detection (blocking
        # breaks bank logins; e.g. TSB, Nationwide)
        "we-stats.com"

        "zimperium.com" # Zimperium: mobile threat defense / app anti-tamper SDK
      ];
    }
    {
      rule_set = [
        "geosite-cloudflare" # Cloudflare WAF / Turnstile (e.g. Coinbase, TrueLayer, N26)

        # OneTrust / CookieLaw / Cookiebot (blocking can break banking/fintech UIs; e.g. Coinbase, Cloudflare)
        "geosite-consent-management"

        "geosite-hcaptcha"
        "geosite-intercom" # Intercom (in-app help/messenger SDK)
        "geosite-zendesk" # Zendesk (in-app help/support widget; e.g. SumUp)
      ];
    }
  ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules (cn_override_rules ++ rules)); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
          // {
            tag = out;
            detour = out;
          }
        );
        rules =
          let
            mkSbRules = mylib.mkSbRules true;
          in
          lib.mkMerge [
            (lib.mkOrder realIpPri (mkSbRules out cn_override_rules))
            (lib.mkOrder fakeIpPri (mkSbRules out rules))
          ];
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Direct";
    }
  );
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder sniffPri (
          # TODO: TEST: Pin to IPv4 so fraud SDKs see the same egress IP as IPv4-only merchant APIs (e.g. Oracle signup-api vs
          # dual-stack hCaptcha / Akamai front ends); a v4/v6 mix triggers "network change" errors
          mylib.mkSbRules' false {
            action = "resolve";
            strategy = "ipv4_only";
          } rules
          ++ mkSbRules out (cn_override_rules ++ rules)
        ))
        (lib.mkOrder noSniffPri (mkSbRules out [ { rule_set = [ "geoip-cloudflare" ]; } ]))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) defaultCfg urlPrefix;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-cloudflare";
          url = "${urlPrefix}/geo/geoip/cloudflare.srs";
        }
        {
          tag = "geosite-cloudflare";
          url = "${urlPrefix}/geo/geosite/cloudflare.srs";
        }
        {
          tag = "geosite-consent-management";
          url = "${urlPrefix}/geo/geosite/category-consent-management.srs";
        }
        {
          tag = "geosite-hcaptcha";
          url = "${urlPrefix}/geo/geosite/hcaptcha.srs";
        }
        {
          tag = "geosite-intercom";
          url = "${urlPrefix}/geo/geosite/intercom.srs";
        }
        {
          tag = "geosite-zendesk";
          url = "${urlPrefix}/geo/geosite/zendesk.srs";
        }
      ];
  };
}
