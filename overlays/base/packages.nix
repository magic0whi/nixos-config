_final: prev: {
  # https://github.com/serokell/deploy-rs/issues/413 (`--remote-build` fails on Lix)
  deploy-rs = prev.deploy-rs // {
    deploy-rs = prev.deploy-rs.deploy-rs.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./patches/deploy-rs-copy-plain-drv.patch ];
    });
  };

  # Pin sing-box to 1.14.10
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
