{
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  sniffPri,
  ...
}:
let
  out = "Untrusted";
in
{
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Block";
    }
  );
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        # Plain HTTP (detected by sniffing)
        (lib.mkOrder sniffPri (
          mkSbRules out [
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
                  invert = true;
                  # Windows CTL updates
                  domain = [ "ctldl.windowsupdate.com" ];
                  domain_suffix = [
                    # XiaoAi speaker speech gateway
                    "speech.ai.xiaomi.com"

                    # WeChat/Weixin MMTLS short-link
                    "wechat.com"
                    "wechatpay.cn"
                    "weixin.qq.com"
                  ];
                }
              ];
            }
          ]
        ))
        # Bare-IP connections
        # (lib.mkOrder sniffPri (
        #   mkSbRules out [
        #     {
        #       type = "logical";
        #       mode = "and";
        #       rules = [
        #         # NOTE: Wechat will randomly pick port to perform HTTPDNS queries
        #         # Ports utilized by Wechat's HTTPDNS
        #         {
        #           port = [
        #             80
        #             443
        #             853
        #             8053
        #             8080
        #             8443
        #           ];
        #         }
        #         # Selects bare-IP connections
        #         {
        #           invert = true;
        #           domain_regex = [ ".+" ];
        #         }
        #         {
        #           invert = true;
        #           ip_is_private = true;
        #         }
        #       ];
        #     }
        #   ]
        # ))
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
    ];
  };
}
