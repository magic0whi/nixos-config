{
  const,
  features,
  inputs,
  lib,
  machineConfigs,
  mkConst,
  mkMypkg,
  mylib,
  mypkg,
  ...
}:
let
  name = baseNameOf ./.;
  # TODO: import common modules here is bad practice, blacklist from
  # `const.features` instead
  modules =
    (with inputs; [
      nixos-hardware.nixosModules.starfive-visionfive-2

      # nixos.seat.tui
      # lanzaboote.nixosModules.default
      # niks3.nixosModules.niks3-auto-upload

      # nixos.seat.gui
      # noctalia-greeter.nixosModules.default
    ])
    ++ (with features; common.base ++ nixos.base)
    ++ map mylib.relToRoot (
      let
        common = "modules/common";
        nixos_headless = "modules/nixos_headless";
        nixos_gui = "modules/nixos_gui";
      in
      [
        # common.seat
        "${common}/fonts.nix"
        # "${common}/niks3-auto-upload.nix"
        "${common}/packages.nix"
        "${common}/sing-box-client-mobile.nix"
        "${common}/sing-box-client.nix"
        "${common}/ssh.nix"

        "${nixos_headless}/iwd.nix"

        # nixos.seat.tui
        "${nixos_headless}/binfmt.nix"
        "${nixos_headless}/fhs.nix"
        "${nixos_headless}/fonts.nix"
        "${nixos_headless}/krnl-compat.nix"
        "${nixos_headless}/packages.nix"
        "${nixos_headless}/power-mgmt.nix"
        # "${nixos_headless}/secureboot.nix"
        # "${nixos_headless}/zfs.nix"

        "${nixos_gui}/kmscon.nix"

        # nixos.seat.gui
        # "${nixos_gui}/bluetooth.nix"
        # "${nixos_gui}/chromium.nix"
        # "${nixos_gui}/peripherals.nix"
        # "${nixos_gui}/pipewire.nix"
        # "${nixos_gui}/security.nix"
        # "${nixos_gui}/steam.nix"
        # "${nixos_gui}/wayland.nix"

        "modules/services/nix-ssh-serve.nix"
        "modules/services/traefik.nix"
      ]
    );
  hmModules =
    let
      common_headless = "modules/common_hm_headless";
    in
    (with features.hm.common; base)
    ++ map mylib.relToRoot [
      # common.seat
      # "${common_headless}/ai" No
      # "${common_headless}/cloud-providers.nix" No
      "${common_headless}/dev-env.nix"
      # "${common_headless}/rclone.nix" No
      "${common_headless}/git.nix"
      "${common_headless}/gpg.nix"
      # "${common_headless}/nix.nix" No
      # "${common_headless}/nvim" No
      "${common_headless}/packages.nix"
      "${common_headless}/ssh.nix"
      # "${common_headless}/syncthing.nix" # No
      "${common_headless}/zellij.nix"
      # "${common_headless}/debug.nix"

      # nixos
      # "${nixos_headless}/impermanence.nix"
      # "${nixos_headless}/udiskie.nix"
    ]
    ++ lib.singleton {
      # The catppuccin/nix sets the option `catppuccin.sources` to `lib.mkDefault self.packages.${hostPlatform.system}`,
      # (https://github.com/catppuccin/nix/blob/d2b653be78294630715f2a638485fceb24e392a6/flake.nix#L41)
      # which points to flake's packages set uses a native riscv64 nixpkgs which
      # bypasses cross-compilation and bootstraps a whole riscv64 stdenv under binfmt.
      # Assign `{}` to override it, so it fallbacks to HM's pkgs
      # (https://github.com/catppuccin/nix/blob/d2b653be78294630715f2a638485fceb24e392a6/modules/global.nix#L62)
      catppuccin.sources = { };
    };

  nixosCfgs =
    builtins.mapAttrs
      (
        _: buildPlatform:
        let
          # `mypkg` and `const` use the native riscv64 nixpkgs, so their
          # packages would be built natively under QEMU.
          # Rebuild the package parts from a cross nixpkgs instead
          cross_pkgs = inputs.nixpkgs.legacyPackages.${buildPlatform}.pkgsCross.riscv64;
          is_cross = buildPlatform != null;
        in
        inputs.nixpkgs.lib.nixosSystem (
          mylib.mkOsConfiguration {
            inherit
              hmModules
              machineConfigs
              mylib
              name
              ;
            const = if is_cross then mkConst cross_pkgs else const;
            mypkg = if is_cross then mkMypkg cross_pkgs else mypkg;
            machinePath = ./.;
            modules = modules ++ lib.optional is_cross { nixpkgs = { inherit buildPlatform; }; };
            overlays =
              (with features; common.baseOverlays ++ nixos.seat.guiOverlays)
              ++ lib.singleton (
                if is_cross then
                  import (mylib.relToRoot "overlays/riscv64-linux/cross-fix.nix") { inherit lib; }
                else
                  import (mylib.relToRoot "overlays/riscv64-linux/native-fix.nix") { inherit lib; }
              );
          }
        )
      )
      {
        ${name} = null;
        "${name}_aarch64-darwin" = "aarch64-darwin";
        "${name}_x86_64-linux" = "x86_64-linux";
      };
in
{
  _DEBUG = {
    inherit
      name
      modules
      hmModules
      ;
  };
  nixos_configurations = nixosCfgs;
  # `diskoImages` builds the image inside a Linux VM on the build platform,
  # which the aarch64-darwin variant can't provide
  packages = builtins.mapAttrs (_: cfg: cfg.config.system.build.diskoImages) (
    lib.filterAttrs (_: cfg: !cfg.pkgs.stdenv.buildPlatform.isDarwin) nixosCfgs
  );
  # Skip the aarch64-darwin variant: its kernel, BPF and glibc parts only build on Linux
  deploy_nodes = builtins.mapAttrs (
    _: nixosCfg:
    mylib.mkDeployNode {
      nics = nixosCfg.config.vars.hostAddrs.${name};
      inherit nixosCfg;
    }
  ) (lib.filterAttrs (_: cfg: !cfg.pkgs.stdenv.buildPlatform.isDarwin) nixosCfgs);
}
