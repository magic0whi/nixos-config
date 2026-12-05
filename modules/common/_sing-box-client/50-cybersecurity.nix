{
  const,
  dnsServerCfg,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  ...
}:
let
  pri = 0.50;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "Cybersecurity";
  rules = [
    {
      domain_suffix = [
        "adobedtm.com" # Adobe Launch / DTM: tag manager (blocking can break banking portals)
        "awswaf.com" # AWS WAF: bot-control challenge / token SDK
        "braze.com" # Braze: marketing & push SDK (stores IP-derived location)
        "appdynamics.com" # Cisco AppDynamics: agent CDN
        "eum-appdynamics.com" # Cisco AppDynamics: app performance monitoring
        "forter.com" # Forter: fraud prevention & behavioral biometrics
        "fpjs.io" # FingerprintJS: device fingerprinting API (TURN probes blocked in ads-and-telemetry)
        "launchdarkly.com" # LaunchDarkly: feature flags (may gate app features, don't block)
        "medallia.com" # Medallia: customer feedback surveys & experience analytics
        "onfido.app" # Onfido (Entrust): KYC / identity verification cross-device handoff
        "onfido.com" # Onfido (Entrust): KYC / identity verification SDK & API
        "online-metrix.net" # LexisNexis ThreatMetrix: device fingerprinting & fraud scoring
        "siftscience.com" # Sift: device fingerprinting & fraud scoring (cdn.siftscience.com)

        "statsig.com" # Statsig: feature flags / experiments (rotating domains, don't block)
        "statsigapi.net" # Statsig: events + config API
        "statsigcdn.com" # Statsig: CDN
        "assetsconfigcdn.org" # Statsig: config (rotating domain)
        "featureassets.org" # Statsig: initialize (rotating domain)
        "prodregistryv2.org" # Statsig: event log (rotating domain)
        "beyondwickedmapping.org" # Statsig: fallback (rotating domain)

        "we-stats.com" # BioCatch: behavioral biometrics & bank fraud detection (blocking breaks bank logins)
        "zimperium.com" # Zimperium: mobile threat defense / app anti-tamper SDK
      ];
    }
    {
      rule_set = [
        "geosite-cloudflare"
        "geosite-consent-management" # OneTrust / CookieLaw / Cookiebot (blocking can break banking/fintech UIs)
        "geosite-hcaptcha"
        "geosite-intercom" # Intercom (in-app help/messenger SDK)
      ];
    }
  ];
in
{
  dns = {
    servers = lib.singleton (
      dnsServerCfg.direct
      // {
        tag = out;
        detour = out;
      }
    );
    rules = lib.mkOrder fakeip_pri (mylib.mkSbRules true out rules);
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
        (lib.mkOrder sniff_pri (mkSbRules out rules))
        (lib.mkOrder no_sniff_pri (mkSbRules out [ { rule_set = [ "geoip-cloudflare" ]; } ]))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) defaultCfg urlPrefix;
      in
      [
        (
          defaultCfg
          // {
            tag = "geoip-cloudflare";
            url = "${urlPrefix}/geo/geoip/cloudflare.srs";
          }
        )
        (
          defaultCfg
          // {
            tag = "geosite-cloudflare";
            url = "${urlPrefix}/geo/geosite/cloudflare.srs";
          }
        )
        (
          defaultCfg
          // {
            tag = "geosite-consent-management";
            url = "${urlPrefix}/geo/geosite/category-consent-management.srs";
          }
        )
        (
          defaultCfg
          // {
            tag = "geosite-hcaptcha";
            url = "${urlPrefix}/geo/geosite/hcaptcha.srs";
          }
        )
        (
          defaultCfg
          // {
            tag = "geosite-intercom";
            url = "${urlPrefix}/geo/geosite/intercom.srs";
          }
        )
      ];
  };
}
