# Pin sing-box to 1.14.10
_final: prev: {
  sing-box = prev.sing-box.overrideAttrs (
    finalAttrs: prevAttrs: {
      version = "1.14.10";
      src = prevAttrs.src.override {
        tag = "v${finalAttrs.version}";
        hash = "sha256-4o0TyKvWvWUemtue4zj5fPYaBIEOINosQoa96U3mREE=";
      };
      vendorHash = "sha256-m75QKJWYsIJxxUIShwAnDXHu2NDW2SURQUBQjvR0GJo=";
    }
  );
}
