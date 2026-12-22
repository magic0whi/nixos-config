{
  lib,
  self,
  inputs,
  mylib,
  ...
}:
let
  ## BEGIN Functions
  mkMypkg = pkgs: import ./pkgs { inherit pkgs inputs; };
  mkConst =
    pkgs:
    inputs.meta-flake.const
    // import ./const {
      inherit
        inputs
        pkgs
        mylib
        lib
        ;
      inherit (self) nixosConfigurations darwinConfigurations;
    };
  # The args given to machines
  mk_machine_args =
    system:
    let
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in
    {
      inherit
        inputs
        lib
        system
        # For machines whose packages come from another nixpkgs than
        # `legacyPackages.${system}`, e.g. cross-compiled ones
        mkMypkg
        mkConst
        ;
      mypkg = mkMypkg pkgs;
      const = mkConst pkgs;
      mylib =
        let
          mylib_pkg_funcs = mylib.mkForPkgs pkgs;
        in
        mylib
        // mylib_pkg_funcs
        // {
          mkOsConfiguration = mylib_pkg_funcs.mkOsConfiguration_unwrapped inputs;
        };

      features = import ./machines/feature-levels.nix { inherit mylib inputs; };

      machineConfigs = with self; nixosConfigurations // darwinConfigurations;
    };
  import_each_system =
    supported_systems:
    lib.genAttrs supported_systems (system: import ./machines system { inherit lib mylib; } (mk_machine_args system));
  ## END Functions

  ## BEGIN Variables
  nixos_machines = import_each_system [
    "x86_64-linux"
    # "aarch64-linux"
    "riscv64-linux"
  ];
  darwin_machines = import_each_system [ "aarch64-darwin" ];
  nixos_machines_values = builtins.attrValues nixos_machines;
  darwin_machines_values = builtins.attrValues darwin_machines;
  ## END Variables
in
{
  # Merge all the machines into a single attribute set (Multi-arch)
  flake = {
    nixosConfigurations = lib.mergeAttrsList (map (system: system.nixos_configurations or { }) nixos_machines_values);
    darwinConfigurations = lib.mergeAttrsList (map (system: system.darwin_configurations or { }) darwin_machines_values);
    deploy = {
      interactiveSudo = true;
      fastConnection = true;
      nodes = lib.mergeAttrsList (map (i: i.deploy_nodes or { }) (nixos_machines_values ++ darwin_machines_values));
    };
  };
  perSystem =
    { system, ... }:
    {
      # DEBUG: Add attribute sets into allSystems/currentSystem for debugging
      debug = {
        inherit
          inputs
          nixos_machines
          darwin_machines
          ;
        args = mk_machine_args system;
      };
      packages =
        (nixos_machines.${system}.packages or { })
        // (lib.filterAttrs (_: lib.meta.availableOn { inherit system; }) (mkMypkg inputs.nixpkgs.legacyPackages.${system}));
      # `inputs.deploy-rs.lib.${system}` lacks riscv64-linux, the overlay's `lib` doesn't
      checks = (inputs.nixpkgs.legacyPackages.${system}.extend inputs.deploy-rs.overlays.default).deploy-rs.lib.deployChecks (
        self.deploy
        // {
          # Only check configs that have the same CPU architecture as the current system
          nodes = lib.filterAttrs (_: node: node.profiles.system.path.system == system) self.deploy.nodes;
        }
      );
    };
}
