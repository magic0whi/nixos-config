{
  const,
  features,
  inputs,
  lib,
  mylib,
  mypkg,
  ...
}:
let
  name = baseNameOf ./.;
  # TODO: import common modules here is bad practice, blacklist from
  # `const.features` instead
  modules =
    map mylib.relToRoot [
      "modules/vars/forward-auth-services.nix"
      "modules/vars/host-addrs.nix"
      "modules/common/easytier.nix"
      "modules/common/misc.nix"
      "modules/common/nix.nix"
      "modules/common/secrets.nix"
      # "modules/common/shell.nix"
      # "modules/common/ssh.nix"

      # "modules/nixos_headless/firewall.nix"
      "modules/nixos_headless/impermanence.nix"
      # "modules/nixos_headless/misc.nix"
      # "modules/nixos_headless/niks3-auto-upload.nix"
      # "modules/nixos_headless/scx-loader.nix"
      # "modules/nixos_headless/systemd-resolved.nix"
      # "modules/nixos_headless/traffic-quota.nix"
    ]
    ++ lib.singleton {
      # Cross-compile from x86_64: Hydra doesn't cache riscv64, and building natively
      # under binfmt/QEMU means compiling rustc, GHC and several LLVMs emulated
      nixpkgs.buildPlatform = "x86_64-linux";
    };
  nixosCfg = inputs.nixpkgs.lib.nixosSystem (
    mylib.mkOsConfiguration {
      inherit
        name
        mylib
        mypkg
        const
        ;
      machinePath = ./.;
      overlays = (with features; common.baseOverlays ++ nixos.seat.guiOverlays) ++ [
        (_: prev: {
          # Python 3.13 is the current default python3 in nixpkgs unstable
          python3 = prev.python3.override {
            packageOverrides = _: pyprev: {
              numpy = pyprev.numpy.overridePythonAttrs (_: {
                doCheck = false;
              });
            };
          };
          # Also override python313 explicitly in case any package references it directly
          python313 = prev.python313.override {
            packageOverrides = _: pyprev: {
              numpy = pyprev.numpy.overridePythonAttrs (_: {
                doCheck = false;
              });
            };
          };
        })
      ];
      modules =
        modules
        ++ (with inputs; [
          disko.nixosModules.disko
          impermanence.nixosModules.default
          nixos-hardware.nixosModules.starfive-visionfive-2
          sops-nix.nixosModules.sops
        ]);
    }
  );
  nixos_sd_image = inputs.nixpkgs.lib.nixosSystem (
    mylib.mkOsConfiguration {
      inherit
        name
        mylib
        mypkg
        const
        ;
      machinePath = ./.;
      modules =
        modules
        ++ lib.singleton {
          # nixpkgs' sd-image.nix uses its built-in ext4
          disko.enableConfig = false;
          imports = [
            inputs.disko.nixosModules.disko
            "${inputs.nixos-hardware}/starfive/visionfive/v2/sd-image-installer.nix"
          ];
          sdImage.compressImage = false;

          users.users.nixos.password = "test123";

          security.sudo-rs.enable = lib.mkForce false;
        };
    }
  );
in
{
  _DEBUG = {
    inherit
      name
      modules
      ;
  };
  nixos_configurations.${name} = nixosCfg;
  # packages.${name} = nixos_sd_image.config.system.build.images.sd-card; # Generate iso image
  packages.${name} = nixos_sd_image.config.system.build.sdImage;
  deploy_nodes.${name} = mylib.mkDeployNode {
    nics = nixosCfg.config.vars.hostAddrs.${name};
    inherit nixosCfg;
  };
}
