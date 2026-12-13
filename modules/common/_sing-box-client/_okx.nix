# OKX endpoints inside geosite-cn: overseas Alibaba Cloud eKYC / device risk endpoints (via aliyuncs.com) and OKX's
# rotating mirror domains (web3/www/wspri/wsdexpri/okxwspri mirror OKX's own hostnames, often fronted by Tencent
# EdgeOne); must resolve ahead of 53-cn.nix (`realip_pri`) and be exempted on exit nodes
{
  domain = [
    "ap-southeast-1-ga.device.saf.aliyuncs.com"
    "cloudauth-device.eu-central-1.aliyuncs.com"

    # JPush push channel (`coinall.ltd` is in geosite-cn). Resolves to an AWS Hong Kong ELB overseas, but to Alibaba
    # Anti-DDoS (geoip-cn) from a CN resolver
    "jpush.coinall.ltd"
  ];
  domain_regex = [
    # OKX-named hosts and private websocket hosts on any mirror domain, e.g. okxweb.fygqjn.cn, mywspri.ouyich.biz, okxwspri.<random>.cn,
    # wsdexpri.huiqianfan.com
    ''^(okx[a-z0-9-]*|[a-z0-9-]*ws(dex)?pri)\.[a-z0-9.-]+$''
  ];
  # Mirrors seen so far, for their web3./www. hosts, which have no OKX-specific hostname to match
  domain_suffix = [
    "fygqjn.cn"
    "gihiji.com"
    "guswjp.cn"
    "huiqianfan.com"
  ];
}
