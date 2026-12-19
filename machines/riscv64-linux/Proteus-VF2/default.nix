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
    let
      common = "modules/common";
      nixos_headless = "modules/nixos_headless";
      # nixos_gui = "modules/nixos_gui";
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
      "${common}/fonts.nix"
      # "${common}/niks3-auto-upload.nix"
      "${common}/packages.nix"
      "${common}/sing-box-client-mobile.nix"
      "${common}/sing-box-client.nix"
      "${common}/ssh.nix"

      # nixos.base
      "${nixos_headless}/easytier.nix"
      "${nixos_headless}/impermanence.nix"
      "${nixos_headless}/launchd-stub.nix"
      "${nixos_headless}/misc.nix"
      "${nixos_headless}/sssd.nix"
      "${nixos_headless}/systemd-resolved.nix"

      # nixos.seat
      # "${nixos_headless}/binfmt.nix"
      # "${nixos_headless}/fhs.nix"
      "${nixos_headless}/fonts.nix"
      "${nixos_headless}/krnl-compat.nix"
      "${nixos_headless}/packages.nix"
      "${nixos_headless}/power-mgmt.nix"
      "${nixos_headless}/remote-build.nix"
      "${nixos_headless}/scx-loader.nix"
      # "${nixos_headless}/secureboot.nix"
      # "${nixos_headless}/zfs.nix"

      # "${nixos_gui}/kmscon.nix"
    ];
  hmModules =
    let
      common_headless = "modules/common_hm_headless";
    in
    (with inputs; [ catppuccin.homeModules.catppuccin ])
    ++ map mylib.relToRoot [
      # common.base
      "modules/vars_hm/hm-firewall.nix"
      "${common_headless}/helix"
      "${common_headless}/hm.nix"
      "${common_headless}/misc.nix"
      "${common_headless}/shell.nix"

      # common.seat
      # "${common_headless}/ai" No
      # "${common_headless}/cloud-providers.nix" No
      # "${common_headless}/dev-env.nix"
      # "${common_headless}/rclone.nix" No
      "${common_headless}/git.nix"
      "${common_headless}/gpg.nix"
      # "${common_headless}/nix.nix" No
      # "${common_headless}/nvim" No
      "${common_headless}/packages.nix"
      "${common_headless}/ssh.nix"
      # "${common_headless}/syncthing.nix" # No
      "${common_headless}/zellij.nix"
      "${common_headless}/debug.nix"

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
  # Every override below works around a cross-compilation problem, so a native build
  # must not get them: `power-profiles-daemon`'s, for one, unsets the `GI_TYPELIB_PATH`
  # that a native build needs
  crossOverlay =
    _: prev:
    let
      # Proc-macros (sqlx-macros) and build scripts are built for the build platform,
      # but `*-sys` crates (libsqlite3-sys, openssl-sys, libgit2-sys) find their libs
      # through `$PKG_CONFIG` (the target wrapper): they link the riscv64 libs, or
      # fall back to a vendored build that lacks build-platform headers. Give them a
      # build-platform pkg-config plus
      # `buildLibs`, and map the wrapper's `PKG_CONFIG_FOR_BUILD` to
      # `HOST_PKG_CONFIG`, which pkg-config-rs reads for build-platform probes.
      # PR: https://github.com/NixOS/nixpkgs/pull/592304
      # Once it lands, `cargoSetupPkgConfig` does the export; drop `preConfigure`
      fix_build_pkg_config =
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
      easytier = fix_build_pkg_config prev.easytier [ prev.buildPackages.sqlite ];
      # sqlx-macros also pulls in sqlx-postgres/mysql with native-tls (openssl-sys)
      atuin = fix_build_pkg_config prev.atuin (
        with prev.buildPackages;
        [
          sqlite
          openssl
        ]
      );
      # vergen (build.rs) pulls in git2 -> libgit2-sys for the build platform
      # It rejects nixpkgs' libgit2 version and builds the vendored copy, which needs
      # zlib headers from the build cc. Its setup hook only fills the search path
      # when the cc itself is in `depsBuildBuild`
      git-trim =
        (fix_build_pkg_config prev.git-trim (
          with prev.buildPackages;
          [
            libgit2
            openssl
            zlib
          ]
        )).overrideAttrs
          (old: {
            depsBuildBuild = old.depsBuildBuild ++ [ prev.buildPackages.stdenv.cc ];
          });
      # `go generate` runs the x86_64 `mangen` helper with `CC=` unset. Go links it
      # externally through `gcc`, which a cross stdenv only has with a target prefix.
      # mangen is pure Go: link it internally. `preBuild` also runs in the go-modules
      # FOD, whose output (and hash) doesn't change
      git-lfs = prev.git-lfs.overrideAttrs (old: {
        preBuild =
          lib.replaceStrings [ "CC= " ] [ "CC= CGO_ENABLED=0 GOFLAGS=\"$GOFLAGS -ldflags=-linkmode=internal\" " ]
            old.preBuild;
      });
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
        configureFlags = old.configureFlags or [ ] ++ [ "ac_cv_file__usr_share_selinux_devel_Makefile=no" ];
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
      # `yarn-berry.yarnBerryConfigHook` is accessed as a passthru attribute on `yarn-berry`,
      # so Nixpkgs splicing doesn't substitute it with `buildPackages.yarn-berry`: it pulls in
      # the target (riscv64) `yarn-berry-offline`, which segfaults under `qemu-riscv64`.
      prettier = prev.prettier.override { yarn-berry = prev.buildPackages.yarn-berry; };
      # yt-dlp's default JS runtime, deno, needs rusty-v8's own rustc, whose cross build
      # panics in bootstrap (`symlink_file ... File exists`). QuickJS is plain C and one of
      # the runtimes yt-dlp supports
      yt-dlp = prev.yt-dlp.override { jsRuntime = prev.quickjs-ng; };
    };

  # numpy's test suite can't run while cross-compiling and is pointless under QEMU,
  # so every variant skips it
  commonOverlay =
    _: prev:
    let
      skip_numpy_check =
        python:
        python.override {
          packageOverrides = _: pyprev: {
            numpy = pyprev.numpy.overridePythonAttrs (_: {
              doCheck = false;
            });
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
    in
    {
      python3 = skip_numpy_check prev.python3;
      # Also override python313 explicitly in case any package references it directly
      python313 = skip_numpy_check prev.python313;
      coreutils = skip_coreutils_tests prev.coreutils;
      coreutils-full = skip_coreutils_tests prev.coreutils-full;
      # qemu-user returns ENOPROTOOPT for IPV6_MULTICAST_IF
      libuv = skip_tests "sed '/udp_multicast_interface6/d' -i test/test-list.h\n" prev.libuv;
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
              ++ lib.optional is_cross crossOverlay;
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
  deploy_nodes.${name} = mylib.mkDeployNode {
    nics = nixosCfgs.${name}.config.vars.hostAddrs.${name};
    nixosCfg = nixosCfgs.${name};
  };
}
