{
  flake = {
    # TIP: If file utilize custom functions, use
    # lib.modules.importApply ./modules/to/export.nix { mylib = ...; };
    nixosModules.traffix-quota = ./machines/x86_64-linux/_cloud/common/traffic-quota.nix;
    homeModules.niri = ./modules/nixos_hm_gui/niri/niri.nix;
  };
}
