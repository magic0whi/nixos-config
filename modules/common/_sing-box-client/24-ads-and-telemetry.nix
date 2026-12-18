{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  fakeIpPri,
  sniffPri,
  ...
}:
let

  out = "AdsAndTelemetry";
  rules = [
    {
      domain_regex = [
        ''-turn\.fpjs\.io$'' # FingerprintJS: WebRTC TURN IP-leak probe
        ''^stun[0-9]*\.l\.google\.com$'' # Google STUN: WebRTC ICE IP-leak probe (avoids Google/Cybersecurity region split)
      ];
      domain_suffix = [
        # LexisNexis ThreatMetrix: WebRTC STUN/TURN IP-leak probe
        "aa.online-metrix.net"

        # Appcues
        "appcues.com" # product tours
        "appcues.net" # API / websocket

        # Datadog
        "browser-intake-datadoghq.eu" # EU RUM / logs intake
        "browser-intake-us5-datadoghq.com" # US5 RUM / logs intake
        "datadoghq.com" # RUM / logs / crash reports

        "bugsnag.com" # Bugsnag: error + session telemetry
        "clevertap-prod.com" # CleverTap: mobile analytics & engagement

        # Heap
        "heap-api.com" # ingest
        "heapanalytics.com" # analytics

        # Impact.com (affiliate & click tracking; e.g. Wealthify)
        "impactcdn.com"
        "ojrq.net"
        "sjv.io"

        # Sprig
        "sprig.com" # in-product surveys
        "userleap.com" # UserLeap (Sprig legacy domain): in-product surveys

        # Survicate (in-app surveys; e.g. Moneybox)
        "survicate.com"
        "survicate-cdn.com"

        # WeChat Channels (视频号): feed API, video CDN and live-stream CDN. `video.qq.com` also serves Tencent Video
        "channels.weixin.qq.com"
        "sni.cdn.weixin.qq.com"
        "video.qq.com"
        "wxlivecdn.com"
        "wxqcloud.qq.com"

        # Misc
        "adalyser.com" # Adalyser: TV/ad attribution
        "adobedc.net" # Adobe Experience Platform Data Collection (analytics)
        "analytics.avcdn.net" # Avast: product analytics (bare avcdn.net serves AV updates, so don't block the apex)
        "apptentive.com" # Apptentive (Alchemer Mobile): in-app surveys & ratings prompts
        "backtrace.io" # Backtrace: crash / error ingest
        "bannerflow.net" # Bannerflow: ad/banner campaign tracking
        "bf.dynatrace.com" # Dynatrace: RUM / mobile telemetry beacons
        "birdie.so" # Birdie support widget
        "branch.io" # Branch: mobile attribution analytics (*.app.link unaffected; e.g. Freetrade)
        "convertexperiments.com" # Convert.com: A/B testing & experimentation analytics (e.g. Wealthify)
        "honeycomb.io" # Honeycomb telemetry
        "hs-analytics.net" # HubSpot analytics
        "intergient.com" # Intergient: ad network / header bidding CDN
        "mixpanel.com" # product analytics
        "moengage.com" # MoEngage: mobile engagement & analytics SDK
        "mparticle.com" # mParticle: CDP / analytics SDK
        "onmaven.app" # Maven support chat
        "p.typekit.net" # Adobe Typekit: font usage tracking pixel
        "paypal-ads.com" # PayPal Ads
        "sentry10.bynder.cloud" # Bynder Sentry: error + CSP report ingest
        "singular.net" # Singular: mobile ad attribution / SKAdNetwork (e.g. Yonder)
        "stun.counterpath.com" # CounterPath (Bria) STUN: WebRTC IP-leak probe (e.g. OKX DE)
        "tanx.com" # Alibaba Tanx: ad exchange
        "threatcast.guardsquare.com" # Guardsquare ThreatCast: mobile app-protection threat telemetry (e.g. OKX DE)
        "zaius.com" # Optimizely Data Platform (formerly Zaius): CDP / analytics (e.g. HSBC)
      ];
    }
    {
      rule_set = [
        "geosite-adjust"
        "geosite-ads-and-telemetry"
        "geosite-segment"
        "geosite-sentry"
      ];
    }
  ];
in
{
  dns = lib.mkIf (!isFakeIP) {
    servers = lib.singleton (
      dnsServerCfg.direct
      // {
        tag = out;
        detour = out;
      }
    );
    rules = lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
  };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Direct";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = map (rule_set: ruleSetCfg.defaultCfg // rule_set) [
      {
        tag = "geosite-adjust";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/adjust.srs";
      }
      {
        tag = "geosite-ads-and-telemetry";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-ads-and-telemetry.srs";
      }
      {
        tag = "geosite-segment";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/segment.srs";
      }
      {
        tag = "geosite-sentry";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/sentry.srs";
      }
    ];
  };
}
