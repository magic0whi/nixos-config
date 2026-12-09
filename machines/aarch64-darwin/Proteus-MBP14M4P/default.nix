{
  # system,
  const,
  features,
  machineConfigs,
  mylib,
  mypkg,

  agent-skills,
  deploy-rs,
  nix-darwin,
  nixos-secrets,
  nixvim,
  omniwm-nix,
  ...
}:
let
  name = baseNameOf ./.;
  darwin_system = nix-darwin.lib.darwinSystem (
    mylib.mkOsConfiguration {
      inherit
        name
        mylib
        mypkg
        const
        machineConfigs
        ;
      overlays = with features; common.baseOverlays;
      machinePath = ./.;
      specialArgs = {
        inherit
          agent-skills
          deploy-rs
          nixvim
          ;
        mySecrets = nixos-secrets;
        omniwmLib = omniwm-nix.lib;
      };
      modules =
        (with features.common; base ++ seat) ++ features.darwin ++ map mylib.relToRoot [ "modules/services/traefik.nix" ];
      hmModules = (with features.hm.common; base ++ seat) ++ features.hm.darwin;
    }
  );
in
{
  _DEBUG = { inherit name; };
  darwin_configurations.${name} = darwin_system;
  # It’s only possible to cross compile between aarch64-darwin and x86_64-darwin
  # Ref: https://nix.dev/tutorials/cross-compilation.html#determining-the-host-platform-config
  deploy_nodes.${name} = mylib.mkDeployNode {
    nics = darwin_system.config.vars.hostAddrs.${name};
    nixosCfg = darwin_system;
    isDarwin = true;
  };
  # deploy_nodes.${name} = {
  #   ...
  #   profiles.system = {
  #     path = deploy-rs.lib.${system}.activate.darwin darwin_system;
  #     ...
  #   };
  # };
}
