{
  const,
  lib,
  mylib,
  ruleSetCfg,
  ...
}:
let
  pri = 0.01;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  # fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  defCfg.action = "reject";
  rules = [
    {
      domain_suffix = [
        "2miners.com"
        "donate.v2.xmrig"
        "supportxmr.com"
      ];
    }
    {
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
  dns.rules = lib.mkOrder realip_pri (mylib.mkSbRules' true defCfg rules);
  route = {
    rules =
      let
        mkSbRules' = mylib.mkSbRules' false;
      in
      lib.mkMerge [
        (lib.mkOrder no_sniff_pri (
          mkSbRules' defCfg [
            {
              process_name = [
                "xmrig"
                "xmrig.exe"
              ];
            }
            {
              # IP-literal HTTPDNS & IP-cert endpoints (no domain SNI even after sniffing)
              ip_cidr = [
                # Aliyun HTTPDNS
                "203.107.1.0/24"

                # Baidu HTTPDNS
                "180.76.76.112/32"
                "180.76.76.200/32"

                # Tencent DNSPod HTTPDNS
                "119.28.28.98/32"
                "119.29.29.98/32"
                "119.29.29.99/32"

                # OKX hardcoded IP-cert endpoints (CN & HK Alibaba Cloud)
                "8.210.73.205/32"
                "47.97.124.22/32"
                "47.98.188.132/32"
                "47.99.54.158/32"
                "47.242.92.56/32"
              ];
            }
            {
              # Public CN DNS IPs also used for HTTPDNS/DoH/DoT; keep port 53 for hijack-dns
              ip_cidr = [
                "119.28.28.28/32"
                "119.29.29.29/32"
                "182.254.116.116/32"
              ];
              port = [
                80
                443
                853
              ];
            }
          ]
        ))
        (lib.mkOrder sniff_pri (
          mkSbRules' defCfg (
            rules
            ++ [
              # Block DoH used by apps (e.g. OKX) to bypass FakeIP, while still allowing local `doggo` queries
              {
                type = "logical";
                mode = "and";
                rules = [
                  {
                    domain = [ "dns.google" ];
                    domain_suffix = [ "cloudflare-dns.com" ];
                  }
                  {
                    invert = true;
                    process_name = [ "doggo" ];
                  }
                ];
              }
              # Block plain HTTP (detected by sniffing)
              {
                type = "logical";
                mode = "and";
                rules = [
                  { protocol = "http"; }
                  {
                    # Connectivity checks (captive portal detection, etc.) and CA OCSP/CRL checks are plain HTTP
                    invert = true;
                    rule_set = [
                      "geosite-category-cas"
                      "geosite-connectivity-check"
                    ];
                  }
                  {
                    # Windows CTL updates (plain HTTP) and WeChat/Weixin MMTLS short-link (HTTP framing on port 80)
                    invert = true;
                    domain = [ "ctldl.windowsupdate.com" ];
                    domain_suffix = [
                      "wechat.com"
                      "weixin.qq.com"
                    ];
                  }
                ];
              }
            ]
          )
        ))
      ];
    rule_set = map (cfg: ruleSetCfg.defaultCfg // cfg) [
      {
        tag = "geosite-category-cas";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-cas.srs";
      }
      {
        tag = "geosite-connectivity-check";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/connectivity-check.srs";
      }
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
