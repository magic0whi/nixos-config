# Overseas AlipayHK / Alipay+ / Ant International endpoints (in geosite-cn via
# alipay.hk, alipay.com, alipayobjects.com, marmot-cloud.com, alibaba.com,
# alicdn.com); must resolve ahead of 53-cn.nix (`realip_pri`) and be exempted on
# exit nodes
{
  domain = [
    "ac.alipay.com"
    "activityservice.alibaba.com"
    "asearch.alicdn.com"
    "gw-intl.alipayobjects.com"
    "icem.alipay.com"
    "ilce.alicdn.com"
    "imdap-sea.alipay.com"
    "imgs-ac.alipay.com"
    "render-intl.alipay.com"
    "render-intl.alipayobjects.com"
  ];
  domain_suffix = [
    "alipay.hk"
    "marmot-cloud.com"
  ];
}
