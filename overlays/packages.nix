nixpkgs-mainline: final: prev:
let
  is_cross = prev.stdenv.buildPlatform != prev.stdenv.hostPlatform;
  mainline_recipe = name: "${nixpkgs-mainline}/pkgs/by-name/${builtins.substring 0 2 name}/${name}/package.nix";
in
{
  # https://github.com/serokell/deploy-rs/issues/413 (`--remote-build` fails on Lix)
  deploy-rs = prev.deploy-rs // {
    deploy-rs = prev.deploy-rs.deploy-rs.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./patches/deploy-rs-copy-plain-drv.patch ];
    });
  };

  # EasyTier 2.7.1: 2.7.0's portable-core refactor (#2451) left `easytier-core` on a
  # single-threaded runtime, ignoring `multi_thread`; 2.7.1 restores per-instance
  # executors (#2658)
  # TODO: Drop once nixpkgs has 2.7.1
  easytier = final.callPackage (mainline_recipe "easytier") { };

  # scx 1.1.4's vendored libbpf-sys fails on aarch64: newer arm64 uapi headers (asm/sigcontext.h, asm/ptrace.h) use
  # `__u128`, which libbpf's include/linux/types.h shim doesn't define. 1.1.5 builds (and is cached on Hydra)
  # TODO: Drop once nixpkgs has scx 1.1.5
  scx =
    if !is_cross && prev.stdenv.hostPlatform.isAarch64 then
      nixpkgs-mainline.legacyPackages.${prev.stdenv.hostPlatform.system}.scx
    else
      prev.scx;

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
