nixpkgs-mainline: final: prev:
let
  is_cross = prev.stdenv.buildPlatform != prev.stdenv.hostPlatform;
  mainline_recipe = name: "${nixpkgs-mainline}/pkgs/by-name/${builtins.substring 0 2 name}/${name}/package.nix";
in
{
  # https://github.com/serokell/deploy-rs/issues/413 (`--remote-build` fails on Lix)
  deploy-rs = prev.deploy-rs // {
    deploy-rs = prev.deploy-rs.deploy-rs.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../pkgs/patches/deploy-rs-copy-plain-drv.patch ];
    });
  };

  # EasyTier 2.7.1: 2.7.0's portable-core refactor (#2451) left `easytier-core` on a
  # single-threaded runtime, ignoring `multi_thread`; 2.7.1 restores per-instance
  # executors (#2658)
  # TODO: Drop once nixpkgs has 2.7.1
  easytier = final.callPackage (mainline_recipe "easytier") { };

  # sing-box (and matching cronet-go) from mainline nixpkgs, pinned to 1.14.10. Native
  # hosts take mainline's package set as is
  sing-box =
    (
      if is_cross then
        final.callPackage (mainline_recipe "sing-box") { }
      else
        nixpkgs-mainline.legacyPackages.${prev.stdenv.hostPlatform.system}.sing-box
    ).overrideAttrs
      (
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
// prev.lib.optionalAttrs is_cross { cronet-go = final.callPackage (mainline_recipe "cronet-go") { }; }
