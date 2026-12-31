# https://github.com/serokell/deploy-rs/issues/413 (`--remote-build` fails on Lix)
_final: prev: {
  deploy-rs = prev.deploy-rs // {
    deploy-rs = prev.deploy-rs.deploy-rs.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./_patches/deploy-rs-copy-plain-drv.patch ];
    });
  };
}
