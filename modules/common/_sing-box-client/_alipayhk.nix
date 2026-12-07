# Overseas AlipayHK / Alipay+ / Ant International endpoints (in geosite-cn via
# alipay.hk, alipay.com, alipayobjects.com, marmot-cloud.com, alibaba.com); must
# resolve ahead of 53-cn.nix (`realip_pri`) and be exempted on exit nodes
{
  domain = [
    "ac.alipay.com"
    "activityservice.alibaba.com"
    "gw-intl.alipayobjects.com"
    "icem.alipay.com"
    "imdap-sea.alipay.com"
    "imgs-ac.alipay.com"
    "render-intl.alipay.com"
  ];
  domain_suffix = [
    "alipay.hk"
    "marmot-cloud.com"
  ];
}
