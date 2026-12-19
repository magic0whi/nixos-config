{
  lib,
  mylib,
  sniffPri,
  ...
}:
{
  # NOTE: Only classic STUN that matched nothing above is rejected here.
  # TURN/STUN over TLS or QUIC is sniffed as tls/quic, not stun, and is unaffected.
  route.rules = lib.mkOrder sniffPri (mylib.mkSbRules' false { action = "reject"; } [ { protocol = "stun"; } ]);
}
