# Take sing-box (and matching cronet-go) from mainline nixpkgs
# When cross-compiling, `legacyPackages.<host system>` is a *native* package set for
# the host: its stdenv bootstraps under QEMU (and its coreutils tests fail there).
# Call mainline's recipes with this cross package set instead
nixpkgs-mainline: final: prev:
let
  is_cross = prev.stdenv.buildPlatform != prev.stdenv.hostPlatform;
  mainline_recipe = name: "${nixpkgs-mainline}/pkgs/by-name/${builtins.substring 0 2 name}/${name}/package.nix";
in
{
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
