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
  pri = 0.24;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "AdsAndTelemetry";
  rules = [
    {
      domain_regex = ''-turn\.fpjs\.io$''; # FingerprintJS: WebRTC TURN IP-leak probe
      domain_suffix = [
        "adobedc.net" # Adobe Experience Platform Data Collection (analytics)
        "appcues.com" # Appcues product tours
        "appcues.net" # Appcues API / websocket
        "bannerflow.net" # Bannerflow: ad/banner campaign tracking
        "bf.dynatrace.com" # Dynatrace: RUM / mobile telemetry beacons
        "birdie.so" # Birdie support widget
        "browser-intake-datadoghq.eu" # Datadog EU RUM / logs intake
        "bugsnag.com" # Bugsnag: error + session telemetry
        "clevertap-prod.com" # CleverTap: mobile analytics & engagement
        "datadoghq.com" # Datadog: RUM / logs / crash reports
        "heap-api.com" # Heap ingest
        "heapanalytics.com" # Heap analytics
        "honeycomb.io" # Honeycomb telemetry
        "hs-analytics.net" # HubSpot analytics
        "mixpanel.com" # product analytics
        "onmaven.app" # Maven support chat
        "sentry10.bynder.cloud" # Bynder Sentry: error + CSP report ingest
        "sprig.com" # Sprig: in-product surveys
        "userleap.com" # UserLeap (Sprig legacy domain): in-product surveys
      ];
    }
    {
      rule_set = [
        "geosite-ads-and-telemetry"
        "geosite-sentry"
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
    rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out rules);
    rule_set = map (rule_set: ruleSetCfg.defaultCfg // rule_set) [
      {
        tag = "geosite-ads-and-telemetry";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-ads-and-telemetry.srs";
      }
      {
        tag = "geosite-sentry";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/sentry.srs";
      }
    ];
  };
}
