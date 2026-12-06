# Overseas Alibaba Cloud eKYC / device risk endpoints (in geosite-cn via aliyuncs.com);
# must resolve ahead of 53-cn.nix (`realip_pri`) and be exempted on exit nodes in modules/services/sing-box.nix
[
  {
    domain = [
      "ap-southeast-1-ga.device.saf.aliyuncs.com"
      "cloudauth-device.eu-central-1.aliyuncs.com"
    ];
  }
]
