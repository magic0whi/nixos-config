{
  const,
  features,
  inputs,
  lib,
  machineConfigs,
  mylib,
  mypkg,
  ...
}:
let
  name = baseNameOf ./.;
  # TODO: import common modules here is bad practice, blacklist from
  # `const.features` instead
  modules =
    let
      common = "modules/common";
      nixos_headless = "modules/nixos_headless";
      nixos_gui = "modules/nixos_gui";
    in
    (with inputs; [
      nixos-hardware.nixosModules.starfive-visionfive-2

      disko.nixosModules.disko
      impermanence.nixosModules.default
      # lix-module.nixosModules.default
      sops-nix.nixosModules.sops

      # niks3.nixosModules.niks3-auto-upload
    ])
    ++ map mylib.relToRoot [
      # common.base
      "modules/vars/forward-auth-services.nix"
      "modules/vars/host-addrs.nix"

      "${common}/debug.nix"
      "${common}/easytier.nix"
      "${common}/misc.nix"
      "${common}/nix.nix"
      "${common}/secrets.nix"
      "${common}/shell.nix"

      # common.seat
      # "${common}/fonts.nix" # WARN: Long time to build
      # "${common}/niks3-auto-upload.nix"
      # "${common}/packages.nix"
      "${common}/sing-box-client-mobile.nix"
      "${common}/sing-box-client.nix"
      "${common}/ssh.nix"

      # nixos.base
      "${nixos_headless}/easytier.nix"
      "${nixos_headless}/impermanence.nix"
      "${nixos_headless}/misc.nix"
      "${nixos_headless}/sssd.nix"
      "${nixos_headless}/systemd-resolved.nix"

      # nixos.seat
      # "${nixos_headless}/binfmt.nix"
      # "${nixos_headless}/fhs.nix"
      # "${nixos_headless}/fonts.nix"
      # "${nixos_headless}/krnl-compat.nix"
      # "${nixos_headless}/packages.nix"
      "${nixos_headless}/power-mgmt.nix"
      "${nixos_headless}/remote-build.nix"
      "${nixos_headless}/scx-loader.nix"
      # "${nixos_headless}/secureboot.nix"
      # "${nixos_headless}/sing-box-client-mobile.nix"
      # "${nixos_headless}/zfs.nix"

      "${nixos_gui}/kmscon.nix"
    ]
    ++ lib.singleton {
      # Cross-compile from x86_64: Hydra doesn't cache riscv64, and building natively
      # under binfmt/QEMU means compiling rustc, GHC and several LLVMs emulated
      nixpkgs.buildPlatform = "x86_64-linux";
    };
  hmModules =
    let
      headless = "modules/common_hm_headless";
    in
    (with inputs; [ catppuccin.homeModules.catppuccin ])
    ++ map mylib.relToRoot [
      "modules/vars_hm/hm-firewall.nix"
      "${headless}/helix"
      "${headless}/hm.nix"
      "${headless}/misc.nix"
      "${headless}/shell.nix"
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
  nixosCfg = inputs.nixpkgs.lib.nixosSystem (
    mylib.mkOsConfiguration {
      inherit
        const
        machineConfigs
        mylib
        mypkg
        name
        ;
      machinePath = ./.;
      overlays = (with features; common.baseOverlays ++ nixos.seat.guiOverlays) ++ [
        (
          _: prev:
          let
            # sqlx-macros is a proc-macro built for the build platform, but libsqlite3-sys
            # (and openssl-sys) find their libs through `$PKG_CONFIG` (the target wrapper)
            # and link the riscv64 ones. Give them a build-platform pkg-config plus
            # `buildLibs`, and map the wrapper's `PKG_CONFIG_FOR_BUILD` to
            # `HOST_PKG_CONFIG`, which pkg-config-rs reads for build-platform probes.
            # PR: https://github.com/NixOS/nixpkgs/pull/592304
            # Once it lands, `cargoSetupPkgConfig` does the export; drop `preConfigure`
            fix_sqlx_macros =
              pkg: buildLibs:
              pkg.overrideAttrs (old: {
                depsBuildBuild = old.depsBuildBuild or [ ] ++ [ prev.pkgsBuildBuild.pkg-config ];
                nativeBuildInputs = old.nativeBuildInputs ++ buildLibs;
                preConfigure = old.preConfigure or "" + ''
                  if [[ -n "''${PKG_CONFIG_FOR_BUILD-}" && ! -v HOST_PKG_CONFIG ]]; then
                    export HOST_PKG_CONFIG="$PKG_CONFIG_FOR_BUILD"
                  fi
                '';
              });
          in
          {
            # Chromium drives one `clang_base_path` for both host tools and target code
            # (`--target=riscv64-linux-gnu`), but nixpkgs points it at the native wrapper,
            # which injects x86_64 glibc headers (`gnu/stubs-32.h` not found). Dispatch
            # target compiles to the cross wrapper of the same LLVM
            # ISSUE: https://github.com/NixOS/nixpkgs/issues/599930
            cronet-go = prev.cronet-go.overrideAttrs (old: {
              passthru = old.passthru // {
                build-naive = old.passthru.build-naive.overrideAttrs {
                  patches = [
                    (prev.replaceVars "${prev.path}/pkgs/by-name/cr/cronet-go/build-naive.patch" {
                      gn = lib.getExe prev.buildPackages.gn;
                      clang_base_path = prev.buildPackages.symlinkJoin {
                        name = "llvmCcAndBintools-cross";
                        paths = with prev.buildPackages.rustc.llvmPackages; [
                          llvm
                          stdenv.cc
                        ];
                        postBuild =
                          let
                            inherit (prev.buildPackages.rustc.llvmPackages) clang stdenv;
                            dispatch =
                              cc:
                              prev.buildPackages.writeShellScript "dispatch-${cc}" ''
                                for arg; do
                                  if [[ $arg == --target=${prev.stdenv.hostPlatform.parsed.cpu.name}-* ]]; then
                                    exec ${clang}/bin/${clang.targetPrefix}${cc} "$@"
                                  fi
                                done
                                exec ${stdenv.cc}/bin/${cc} "$@"
                              '';
                          in
                          ''
                            ln -sf ${dispatch "clang"} $out/bin/clang
                            ln -sf ${dispatch "clang++"} $out/bin/clang++
                          '';
                      };
                    })
                  ];
                };
              };
            });
            easytier = fix_sqlx_macros prev.easytier [ prev.buildPackages.sqlite ];
            # sqlx-macros also pulls in sqlx-postgres/mysql with native-tls (openssl-sys)
            atuin = fix_sqlx_macros prev.atuin (
              with prev.buildPackages;
              [
                sqlite
                openssl
              ]
            );
            # Under strictDeps, `buildInputs` aren't on PATH: configure can't find the
            # target krb5's `krb5-config` (`AC_PATH_TOOL`), and make can't run glib's
            # `gdbus-codegen`. Feed configure's documented `KRB5_CFLAGS`/`KRB5_LIBS`
            # overrides from the target pkg-config, and add a build-platform glib. The
            # Makefile also hard-codes `AR = ar`, which only exists target-prefixed
            realmd = prev.realmd.overrideAttrs (old: {
              nativeBuildInputs = old.nativeBuildInputs ++ [ prev.buildPackages.glib ];
              makeFlags = old.makeFlags or [ ] ++ [ "AR=${prev.stdenv.cc.targetPrefix}ar" ];
              preConfigure = old.preConfigure or "" + ''
                export KRB5_CFLAGS="$($PKG_CONFIG --cflags krb5)"
                export KRB5_LIBS="$($PKG_CONFIG --libs krb5)"
              '';
            });
            # `AC_CHECK_FILE` refuses to run when cross compiling; the file never exists
            # in the sandbox, so answer the cache variable like a native build would
            adcli = prev.adcli.overrideAttrs (old: {
              configureFlags = old.configureFlags or [ ] ++ [
                "ac_cv_file__usr_share_selinux_devel_Makefile=no"
              ];
            });
            # 1. Po4a is a build-time doc tool, but sits in `buildInputs`, which drags in
            #   target perl modules that can't cross-build (no dynamic loading in the
            #   cross perl). Use the build platform's instead.
            # 2. Configure also runs a test program to probe Samba's idmap interface;
            #   pass the version (Samba 4.25's `source3/include/idmap.h` defines
            #   `SMB_IDMAP_INTERFACE_VERSION 6`)
            sssd = prev.sssd.overrideAttrs (old: {
              configureFlags = old.configureFlags or [ ] ++ [ "--with-smb-idmap-interface-version=6" ];
              nativeBuildInputs = old.nativeBuildInputs ++ [ prev.buildPackages.perlPackages.Po4a ];
              buildInputs = lib.remove prev.perlPackages.Po4a old.buildInputs;
            });
            # `gobject-introspection`'s setup hook populates `GI_TYPELIB_PATH` with target
            # (riscv64) typelibs from `buildInputs`. During configure/build, build-platform
            # `argparse-manpage` and `shtab` import `powerprofilesctl` (`gi.repository.GLib`),
            # which crashes on the riscv64 typelibs. Unset it for configure/build and restore
            # it in `postBuild` before `gappsWrapperArgsHook` wraps the target binary
            power-profiles-daemon = prev.power-profiles-daemon.overrideAttrs (old: {
              preConfigure = old.preConfigure or "" + ''
                _saved_GI_TYPELIB_PATH="''${GI_TYPELIB_PATH-}"
                unset GI_TYPELIB_PATH
              '';
              postBuild = old.postBuild or "" + ''
                if [[ -n "''${_saved_GI_TYPELIB_PATH-}" ]]; then
                  export GI_TYPELIB_PATH="$_saved_GI_TYPELIB_PATH"
                fi
              '';
            });
            # `scx_utils`' build script pulls in a vendored `libbpf-sys` built for the build
            # platform, which links `-lelf -lz` (and `-lseccomp`); the package only has target libs.
            # The build-platform cc must be a dep too: cargo calls it by path, so otherwise
            # its setup hook never adds the `depsBuildBuild` libs to its search path
            scx = prev.scx // {
              rustscheds = prev.scx.rustscheds.overrideAttrs (old: {
                depsBuildBuild = old.depsBuildBuild or [ ] ++ [
                  prev.buildPackages.stdenv.cc
                  prev.pkgsBuildBuild.elfutils
                  prev.pkgsBuildBuild.zlib
                  prev.pkgsBuildBuild.libseccomp # scx_rustland_core build script
                ];
                # `llvmPackages_22.clang` is the riscv64 cross wrapper here, which forces
                # riscv64 flags and glibc headers onto the `-target bpf` compiles. BPF
                # objects are target independent; use the native x86_64 wrapper like a
                # native build does (`buildPackages`' clang also targets riscv64)
                env = old.env // {
                  BPF_CLANG = lib.getExe prev.pkgsBuildBuild.llvmPackages_22.clang;
                };
                # bindgenHook prepends `--target=<riscv64>` to BINDGEN_EXTRA_CLANG_ARGS in
                # cross builds, overriding scx's `-target bpf` for `bpf_intf.rs` (riscv64
                # clang then rejects `-mcpu=v4`). Drop it: bindgen derives `--target` from
                # cargo's `TARGET` for every call that doesn't set one itself
                preBuild = old.preBuild or "" + ''
                  BINDGEN_EXTRA_CLANG_ARGS="''${BINDGEN_EXTRA_CLANG_ARGS/--target=${prev.stdenv.hostPlatform.config}/}"
                '';
              });
            };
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
          }
        )
      ];
      inherit modules hmModules;
    }
  );
in
{
  _DEBUG = {
    inherit
      name
      modules
      hmModules
      ;
  };
  nixos_configurations.${name} = nixosCfg;
  packages.${name} = nixosCfg.config.system.build.diskoImages;
  deploy_nodes.${name} = mylib.mkDeployNode {
    nics = nixosCfg.config.vars.hostAddrs.${name};
    inherit nixosCfg;
  };
}
