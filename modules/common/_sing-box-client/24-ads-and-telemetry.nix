{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  realIpPri,
  sniffPri,
  mkFakeIpRules,
  ...
}:
let

  out = "AdsAndTelemetry";
  rules = [
    {
      domain_regex = [ ''-turn\.fpjs\.io$'' ]; # FingerprintJS: WebRTC TURN IP-leak probe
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

        # WeChat Channels (视频号) & Live (直播): feed API, Finder video CDNs, and live-stream CDNs.
        # Excludes shared `sni.cdn.weixin.qq.com` (C2C/Moments CDN SNI), `video.qq.com` (Moments `wxsns*.video.qq.com`),
        # and `wxqcloud.qq.com` (Mini Program launch codes)
        "channels-aladin.wxqcloud.qq.com"
        "channels.weixin.qq.com"
        "cwxlive.qlogo.cn"
        "finder.video.qq.com"
        "finder.video.qq.com.cn"
        "findera4.video.qq.com"
        "findermp.video.qq.com"
        "findermp.video.qq.com.cn"
        "findeross.weixin.qq.com"
        "findershort.weixin.qq.com"
        "livepull.myqcloud.com"
        "livepullipv6.myqcloud.com"
        "wechat-channels.logdata.qq.com"
        "wxlivecdn.com"

        # Misc
        "adalyser.com" # Adalyser: TV/ad attribution
        "adobedc.net" # Adobe Experience Platform Data Collection (analytics)
        "analytics.avcdn.net" # Avast: product analytics (bare avcdn.net serves AV updates, so don't block the apex)
        "apptentive.com" # Apptentive (Alchemer Mobile): in-app surveys & ratings prompts
        "backtrace.io" # Backtrace: crash / error ingest
        "bannerflow.net" # Bannerflow: ad/banner campaign tracking
        "bf.dynatrace.com" # Dynatrace: RUM / mobile telemetry beacons
        "bidr.io" # Beeswax (FreeWheel): ad conversion tracking pixel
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
        "geosite-bybit@telemetry"
        "geosite-segment"
        "geosite-sentry"
      ];
    }
  ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules rules); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
          // {
            tag = out;
            detour = out;
          }
        );
        rules = lib.mkOrder realIpPri (mylib.mkSbRules true out rules);
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Block";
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
        tag = "geosite-bybit@telemetry";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/bybit@telemetry.srs";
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
