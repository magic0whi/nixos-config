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

  # numpy's test suite can't run while cross-compiling and is pointless under QEMU,
  # so every variant skips it
  commonOverlay =
    _: prev:
    let
      # numpy's test suite can't run while cross-compiling and is pointless
      # under QEMU, so every variant skips it. pycairo's test suite writes a
      # file named with invalid UTF-8 (`\xff\xff\xff`); the NUC's `utf8only`
      # ZFS datasets reject that, so skip that test when tests run
      skip_python_checks =
        python:
        python.override {
          packageOverrides = _: pyprev: {
            numpy = pyprev.numpy.overridePythonAttrs (_: {
              doCheck = false;
            });
            pycairo =
              if pyprev.pycairo.doInstallCheck or false then
                pyprev.pycairo.overridePythonAttrs (old: {
                  disabledTests = (old.disabledTests or [ ]) ++ [ "test_fspaths" ];
                })
              else
                pyprev.pycairo;
          };
        };
      # Native riscv64 builds run on x86_64 builders under qemu-user, where some
      # tests always fail. Only appended when the tests run, so the cross
      # variants keep their hashes
      skip_tests =
        script: pkg:
        pkg.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + lib.optionalString (old.doCheck or false) script;
        });
      skip_coreutils_tests = skip_tests ''
        # `ulimit -v` kills qemu-user, which reserves a huge guest address space;
        sed '2i echo Skipping split suffix-length test && exit 77' -i ./tests/split/suffix-length.sh
        # qemu-user doesn't forward the signal dispositions env sets
        sed '2i echo Skipping env signal-handler test && exit 77' -i ./tests/env/env-signal-handler.sh
      '';
      # The NUC's ZFS datasets normalize filenames to NFD (`normalization=formD`).
      # Git's tests assume a normalization-preserving filesystem: t0050's
      # TODO tests unexpectedly pass, and t7527's Unicode fsmonitor test fails
      skip_git_tests =
        pkg:
        pkg.overrideAttrs (old: {
          preInstallCheck =
            (old.preInstallCheck or "")
            + lib.optionalString (old.doInstallCheck or false) ''
              disable_test t0050-filesystem
              disable_test t7527-builtin-fsmonitor 'Unicode nfc'
            '';
        });
      # Node's test suite creates filenames with invalid UTF-8 / lone surrogate
      # bytes; the NUC's utf8only ZFS datasets reject them with EILSEQ
      skip_nodejs_tests =
        pkg:
        pkg.overrideAttrs (old: {
          checkFlags =
            if old.doCheck or false then
              map (
                flag: if lib.hasPrefix "CI_SKIP_TESTS=" flag then flag + ",test-fileurltopathbuffer,test-fs-readdir-ucs2" else flag
              ) (old.checkFlags or [ ])
            else
              old.checkFlags or [ ];
        });
    in
    {
      # optics' tests need inspection-testing, which is broken on riscv64 (it relies on GHC's
      # DWARF register mappings). nixpkgs already skips vector's tests for this, not optics'
      haskell = prev.haskell // {
        packageOverrides = lib.composeExtensions prev.haskell.packageOverrides (
          hfinal: hprev: {
            optics =
              if hfinal.inspection-testing.meta.broken then prev.haskell.lib.compose.dontCheck hprev.optics else hprev.optics;
          }
        );
      };
      python3 = skip_python_checks prev.python3;
      # `python3Packages` is built from `python314.pkgs`, and packages may also
      # reference `python313` directly, so override both explicitly
      python313 = skip_python_checks prev.python313;
      python314 = skip_python_checks prev.python314;
      coreutils = skip_coreutils_tests prev.coreutils;
      coreutils-full = skip_coreutils_tests prev.coreutils-full;
      # qemu-user returns ENOPROTOOPT for IPV6_MULTICAST_IF and breaks these
      # timing-sensitive event-loop tests. Apply the extra skips only to the
      # riscv64 target: changing the native buildPackages libuv would also
      # invalidate native cmake and every package built with it
      libuv =
        if prev.stdenv.hostPlatform.isRiscV64 then
          skip_tests ''
            sed -i \
              -e '/TEST_ENTRY.*(loop_stop)/d' \
              -e '/TEST_ENTRY.*(shutdown_eof)/d' \
              -e '/udp_multicast_interface6/d' \
              test/test-list.h
          '' prev.libuv
        else
          skip_tests "sed '/udp_multicast_interface6/d' -i test/test-list.h\n" prev.libuv;
      git = skip_git_tests prev.git;
      nodejs-slim_24 = skip_nodejs_tests prev.nodejs-slim_24;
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
              ++ [ commonOverlay ]
              ++ lib.optional is_cross (import (mylib.relToRoot "overlays/riscv64-linux/cross-fix.nix") { inherit lib; });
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
