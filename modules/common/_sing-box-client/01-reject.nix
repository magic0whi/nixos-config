{
  lib,
  mylib,
  ruleSetCfg,
  realIpPri,
  sniffPri,
  ...
}:
let

  defCfg.action = "reject";
  rules = [
    {
      domain_suffix = [
        # Mining pools
        "2miners.com"
        "donate.v2.xmrig"
        "supportxmr.com"
      ];
      # HTTPDNS missing from geosite-httpdns-cn
      domain = [
        # Alibaba / Taobao / Amap AMDC
        "amdc.m.taobao.com"
        "amdcopen.m.taobao.com"
        "amdc.m.youku.com"
        "amdc.wapa.taobao.com"
        "dispatcher.is.autonavi.com"

        # Alipay
        "amdc.alipay.com"
        "amdc.alipaydns.com"
        "amdc-sibling.alipay.com.cn"
        "amdc-sibling.alipaydns.com"
        "amdc-v6.alipaydns.com"

        # ByteDance HTTPDNS
        "dig.bdurl.net"

        # Present in meta-rules-dat httpdns.srs but not category-httpdns-cn.srs
        "httpdns.calorietech.com"

        # Wechat
        "dns.wechat.com"
        "dns.weixin.qq.com.cn"

        # Xiaomi Mi Home / MiIO cloud (UDP 8053; raw IPs are GeoDNS answers for this host)
        "ot.io.mi.com"
      ];
      domain_regex = [
        # ByteDance TNC (Traffic Network Control / HTTPDNS)
        ''^tnc[0-9]+-[a-z0-9-]+\.(zijieapi|snssdk|toutiaoapi)\.com$''
      ];
    }
    {
      rule_set = [
        "geosite-httpdns-cn"
        "geosite-pcdn"
      ];
    }
  ];
in
{
  dns.rules = lib.mkOrder realIpPri (mylib.mkSbRules' true defCfg rules);
  route = {
    rules = lib.mkOrder sniffPri (
      mylib.mkSbRules' false defCfg (
        rules
        ++ [
          # Block DoH (:443) used by apps (e.g. OKX) to bypass FakeIP,
          # while still allowing DoT (port 853) and local `doggo` queries
          {
            type = "logical";
            mode = "and";
            rules = [
              {
                domain = [
                  "dns.google"
                  "dns.google.com" # Used by Bybit
                ];
                domain_suffix = [ "cloudflare-dns.com" ];
                port = [ 443 ];
              }
              {
                invert = true;
                process_name = [ "doggo" ];
              }
            ];
          }
        ]
      )
    );
    rule_set = map (cfg: ruleSetCfg.defaultCfg // cfg) [
      {
        tag = "geosite-httpdns-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-httpdns-cn.srs";
      }
      {
        tag = "geosite-pcdn";
        url = "https://raw.githubusercontent.com/DDCHlsq/sing-ruleset/ruleset/pcdn.srs";
      }
    ];
  };
}
