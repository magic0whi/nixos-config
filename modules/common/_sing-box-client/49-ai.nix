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
  sniffPri,
  ...
}:
let

  out = "AI";
  rules = [
    {
      domain = [
        "openrouter.ai"

        "api-siri-prod.apple.com"
        "gspe1-ssl.ls.apple.com"
        "guzzoni.smoot.apple.com"
        "tether.edge.apple"
      ];
      domain_suffix = [
        "commandcode.ai"
        "kiro.dev"
        "quillbot.com"
        "udify.app" # Dify Cloud: hosted LLM apps
      ];
    }
    {
      rule_set = [
        "geosite-anthropic"
        "geosite-apple-intelligence"
        "geosite-icloudprivaterelay"
        "geosite-github-copilot" # NOTE: must before Microsoft rules
        "geosite-openai"
        "geosite-perplexity"
        "geosite-xai"
        "geosite-google-gemini"
      ];
    }
    # Leave Bing's CN edges (cn.bing.com, th.bing.com, ...) to later rules
    {
      type = "logical";
      mode = "and";
      rules = [
        { rule_set = [ "geosite-bing" ]; }
        {
          invert = true;
          rule_set = [ "geosite-bing@cn" ];
        }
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
          dnsServerCfg.default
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
      default = "UnitedStates";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-anthropic";
          url = "${urlPrefix}/geo/geosite/anthropic.srs";
        }
        {
          tag = "geosite-icloudprivaterelay";
          url = "${urlPrefix}/geo/geosite/icloudprivaterelay.srs";
        }
        {
          tag = "geosite-apple-intelligence";
          url = "${urlPrefix}/geo/geosite/apple-intelligence.srs";
        }
        {
          tag = "geosite-bing";
          url = "${urlPrefix}/geo/geosite/bing.srs";
        }
        {
          tag = "geosite-bing@cn";
          url = "${urlPrefix}/geo/geosite/bing@cn.srs";
        }
        {
          tag = "geosite-github-copilot";
          url = "${urlPrefix}/geo/geosite/github-copilot.srs";
        }
        {
          tag = "geosite-openai";
          url = "${urlPrefix}/geo/geosite/openai.srs";
        }
        {
          tag = "geosite-perplexity";
          url = "${urlPrefix}/geo/geosite/perplexity.srs";
        }
        {
          tag = "geosite-xai";
          url = "${urlPrefix}/geo/geosite/xai.srs";
        }
        {
          tag = "geosite-google-gemini";
          url = "${urlPrefix}/geo/geosite/google-gemini.srs";
        }
      ];
  };
}
