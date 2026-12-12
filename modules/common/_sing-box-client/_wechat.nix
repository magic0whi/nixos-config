# WeChat International (overseas-registered accounts) edge hosts: sgshort / sglong / sgminorshort on Tencent Cloud
# Singapore. They sit in geosite-cn via wechat.com but time out when dialed from a CN IP; must resolve ahead of
# 53-cn.nix (`realip_pri`) and be exempted on exit nodes
{
  domain_regex = [ ''^sg[a-z]*\.wechat\.com$'' ];
}
