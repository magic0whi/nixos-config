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
      nixos_gui = "modules/nixos_gui";
    in
    (with inputs; [
      nixos-hardware.nixosModules.starfive-visionfive-2

      # nixos.base
      disko.nixosModules.disko
      impermanence.nixosModules.default
      lix-module.nixosModules.default
      sops-nix.nixosModules.sops

      # nixos.seat.tui
      # lanzaboote.nixosModules.default
      # niks3.nixosModules.niks3-auto-upload

      # nixos.seat.gui
      # noctalia-greeter.nixosModules.default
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
      "${nixos_headless}/impermanence.nix"
      "${nixos_headless}/iwd.nix"
      "${nixos_headless}/launchd-stub.nix"
      "${nixos_headless}/misc.nix"
      "${nixos_headless}/sssd.nix"
      "${nixos_headless}/systemd-resolved.nix"

      # nixos.seat.tui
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
      # `ibus`'s configure looks up `vapigen.pc` with the target pkg-config,
      # whose `PKG_CONFIG_PATH` only includes target `buildInputs` under
      # `strictDeps`. `vala` is a build tool in `nativeBuildInputs`
      # (`buildPackages.vala`), so its `lib/pkgconfig/vapigen.pc` is invisible to
      # configure and it reports "Build vala binding no", then fails to compile
      # `engine/simple` because `--pkg=ibus-1.0` was never generated. Put
      # build-platform `vala`'s pkg-config dir on the search path
      fix_ibus_vala =
        pkg:
        pkg.overrideAttrs (old: {
          preConfigure = old.preConfigure or "" + ''
            export PKG_CONFIG_PATH="${prev.buildPackages.vala}/lib/pkgconfig''${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
          '';
        });
      # Hadrian passes the target's libffi/gmp/numactl include and lib dirs to
      # Stage0 Cabal configures and hsc2hs, which run the build-platform compiler.
      # Patch both the Hadrian tool and GHC itself via `ghcSrc`, so Stage0 uses the
      # build-platform libraries from its environment instead
      patch_ghc =
        ghc:
        let
          src = prev.applyPatches {
            name = "${ghc.name}-source-patched";
            inherit (ghc) src;
            patches = [ ./_patches/ghc-9.12-cross-stage0-host-libs.patch ];
          };
        in
        ghc.override { ghcSrc = src; };
    in
    {
      # Only the build-platform package set exposes a usable cross compiler: the
      # target package set throws on `ghc9125` ("use buildPackages"). Leave the
      # native package set's compiler alone: the patch is a no-op there anyway
      haskell = prev.haskell // {
        compiler =
          prev.haskell.compiler
          //
            lib.optionalAttrs
              (prev.stdenv.hostPlatform == prev.stdenv.buildPlatform && prev.stdenv.targetPlatform != prev.stdenv.buildPlatform)
              {
                ghc9125 = patch_ghc prev.haskell.compiler.ghc9125;
              };
      };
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
      # `ncdu`'s build doesn't read a target from the Zig setup hook, so Zig
      # defaults to `native-native` (x86_64) and `translate-c` parses riscv64
      # glibc headers with the wrong ABI (`struct sigevent` incomplete). With
      # the target set, Zig still defaults to an older glibc and its bundled
      # libc stubs lack the versioned symbols (`__isoc23_*@GLIBC_2.38`) that the
      # target glibc headers use, so pass the target glibc version too
      ncdu = prev.ncdu.overrideAttrs (old: {
        zigBuildFlags = old.zigBuildFlags or [ ] ++ [ "-Dtarget=riscv64-linux-gnu.${prev.stdenv.cc.libc.version}" ];
      });
      # `ibus` and the `libOnly` variant used by sdl3 both fail on vapigen lookup;
      # the variant's package calls `ibus.override { libOnly = true; }`, which
      # keeps this `overrideAttrs`
      ibus = fix_ibus_vala prev.ibus;
      # Mercurial's Makefile invokes `cargo rustc` itself instead of the
      # `cargoBuildHook`, so cargo gets no `--target` and builds for the build
      # platform; cc-rs then passes `-m64` to riscv64 gcc. Point cargo at the
      # target; the cargo setup hook already configures the target linker.
      # Cargo then nests the output under the target triple, but setup.py looks
      # for it in `rust/target/release`; teach setup.py to include the target.
      # PyO3 0.27 can't detect the target Python without `PYO3_CROSS_LIB_DIR`
      # and needs the version when cross-compiling. Leave native builds alone
      mercurial =
        if prev.stdenv.buildPlatform == prev.stdenv.hostPlatform then
          prev.mercurial
        else
          prev.mercurial.overrideAttrs (old: {
            env = (old.env or { }) // {
              CARGO_BUILD_TARGET = prev.stdenv.hostPlatform.rust.rustcTargetSpec;
              PYO3_CROSS_PYTHON_VERSION = prev.python3Packages.python.pythonVersion;
            };
            postPatch = old.postPatch or "" + ''
              substituteInPlace setup.py \
                --replace-fail \
                  "rusttargetdir = os.path.join('rust', 'target', 'release')" \
                  'rusttargetdir = os.path.join("rust", "target", os.environ.get("CARGO_BUILD_TARGET", ""), "release")'
            '';
          });
      # `nix-init`'s `preBuild` runs a helper (`cargo run -p license-store-cache`)
      # for the build platform with no `--target`, but the build environment's
      # pkg-config still points at target libraries, so zstd-sys links the
      # riscv64 libzstd into an x86_64 binary. Point that helper at the
      # build-platform pkg-config and zstd
      nix-init = prev.nix-init.overrideAttrs (old: {
        preBuild =
          lib.replaceStrings
            [ "cargo run -p license-store-cache" ]
            [
              "PKG_CONFIG=${prev.pkgsBuildBuild.pkg-config}/bin/pkg-config PKG_CONFIG_PATH=${lib.getDev prev.buildPackages.zstd}/lib/pkgconfig cargo run -p license-store-cache"
            ]
            old.preBuild;
      });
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
  # Skip the aarch64-darwin variant: its kernel, BPF and glibc parts only build on Linux
  deploy_nodes = builtins.mapAttrs (
    _: nixosCfg:
    mylib.mkDeployNode {
      nics = nixosCfg.config.vars.hostAddrs.${name};
      inherit nixosCfg;
    }
  ) (lib.filterAttrs (_: cfg: !cfg.pkgs.stdenv.buildPlatform.isDarwin) nixosCfgs);
}
