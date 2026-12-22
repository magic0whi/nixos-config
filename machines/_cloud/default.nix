{
  inputs,
  machineConfigs,
  mylib,
  mypkg,
  const,
  features,
  lib,
  system,
  ...
}:
{
  # groupDir: machines/<system>/<provider>, one subdir per host plus an optional `_common`
  groupDir,
  # providerDir: provider config shared across systems (e.g. machines/_cloud/OCI)
  providerDir ? null,
}:
let
  names = map (p: baseNameOf p) (mylib.scanPath groupDir);
  nixos_configurations =
    let
      gen_nixos_system =
        name:
        inputs.nixpkgs.lib.nixosSystem (
          mylib.mkOsConfiguration {
            inherit
              name
              mylib
              mypkg
              const
              machineConfigs
              ;
            machinePath = groupDir + "/${name}";
            overlays = with features; common.baseOverlays;
            modules =
              (with features; common.base ++ common.services ++ nixos.base)
              ++ [
                { nixpkgs.hostPlatform = system; }
                ./common
                (mylib.relToRoot "modules/nixos_headless/binfmt.nix")
              ]
              # Per-provider shared configs (e.g. root partition layout, TODO make a specialArgs const.disko.btrfsLayout)
              ++ lib.optional (providerDir != null) providerDir
              # Per-provider, per-system overrides (e.g. x86-only kernel modules)
              ++ lib.optional (builtins.pathExists (groupDir + "/_common")) (groupDir + "/_common");
            hmModules = features.hm.common.base;
          }
        );
    in
    builtins.foldl' (acc: name: acc // { ${name} = gen_nixos_system name; }) { } names;
in
{
  _DEBUG = { inherit names; };
  inherit nixos_configurations;
  packages = builtins.mapAttrs (_: nixos_cfg: nixos_cfg.config.system.build.diskoImages) nixos_configurations;
  deploy_nodes = builtins.mapAttrs (
    name: nixosCfg:
    mylib.mkDeployNode {
      nics = nixosCfg.config.vars.hostAddrs.${name};
      inherit nixosCfg;
    }
  ) nixos_configurations;
}
