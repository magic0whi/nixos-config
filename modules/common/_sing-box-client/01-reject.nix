{
  lib,
  mylib,
  ruleSetCfg,
  realIpPri,
  noSniffPri,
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

        # WeChat (Mars NewDNS/PayNewDNS/SimpleDNS, iLink aenewdns, Tencent Cloud MSDK HTTPDNS)
        "aedns.iot-tencent.com"
        "aedns.iot.wechatpay.cn"
        "aedns.weixin.qq.com"
        "dns.wechat.com"
        "dns.weixin.qq.com.cn"
        "paydns.wechat.com"
        "paydns.wechatpay.cn"
        "paydns.weixin.qq.com"
        "sgilinkdns.wechat.com"
        "tcdns.myqcloud.com"
        "tcdnsipv6.myqcloud.com"
        "udns.weixin.qq.com"
        "usdns.wechat.com"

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
    rules = lib.mkMerge [
      (lib.mkOrder noSniffPri (
        mylib.mkSbRules' false defCfg [
          # Block hardcoded HTTPDNS direct & fallback IPs before sniff / 53-cn geoip-cn,
          # while excluding port 53 so standard DNS to 119.29.29.29 still reaches hijack-dns
          {
            type = "logical";
            mode = "and";
            rules = [
              {
                ip_cidr = [
                  # Tencent / DNSPod MSDK HTTPDNS direct Anycast IPs
                  "119.28.28.88/30"
                  "119.29.29.29/32"
                  "119.29.29.88/30"
                  "119.29.29.98/32"
                  "182.254.116.116/32"
                  # WeChat Mars NewDNS & PayNewDNS builtin fallback IPs
                  "43.156.222.116/32"
                  "43.159.235.61/32"
                  "49.51.190.46/32"
                  "121.51.29.194/32"
                  "123.150.208.86/32"
                  "180.153.201.124/32"
                ];
              }
              {
                invert = true;
                port = [ 53 ];
              }
            ];
          }
          # Block bare-IP UDP SimpleDNS / HTTPDNS fallback (e.g. WeChat MMDns UDP :80 to auth IPs, UDP :8053/:8080)
          {
            type = "logical";
            mode = "and";
            rules = [
              {
                network = [ "udp" ];
                port = [
                  80
                  8053
                  8080
                ];
              }
              {
                invert = true;
                domain_regex = [ ".+" ];
              }
              {
                invert = true;
                ip_is_private = true;
              }
            ];
          }
        ]
      ))
      (lib.mkOrder sniffPri (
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
      ))
    ];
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
