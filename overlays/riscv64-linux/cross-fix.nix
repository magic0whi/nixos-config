{ lib }:
_: prev:
let
  # NOTE: In the cross variant, Nixpkgs builds several package sets,
  # - `pkgsBuildBuild`  x86_64 -> x86_64, target x86_64
  # - `buildPackages`   x86_64 -> x86_64, target riscv64 (the cross compilers)
  # - `pkgs`            x86_64 -> riscv64, target riscv64 (what VF2 installs)
  # isPkgsBuildBuild = with prev.stdenv; buildPlatform == hostPlatform && hostPlatform == targetPlatform;
  isBuildPackages = with prev.stdenv; buildPlatform == hostPlatform && hostPlatform != targetPlatform;
  isPkgs = with prev.stdenv; buildPlatform != hostPlatform && hostPlatform == targetPlatform;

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
  # Some `preBuild`s run `go generate` for the build platform (x86_64) with no
  # cross `CC`; Go then links the cgo-less helper externally through the riscv64
  # gcc, which rejects `-m64`. Insert flags after `envPrefix` (the env
  # assignments before the go command) so the helper links internally.
  # `preBuild` also runs in the go-modules FOD, whose output (and hash) doesn't change
  fix_go_generate_link =
    envPrefix: pkg:
    pkg.overrideAttrs (old: {
      preBuild =
        assert lib.assertMsg (lib.hasInfix envPrefix old.preBuild) "${pkg.pname}: `${envPrefix}` not found in preBuild";
        lib.replaceStrings [ envPrefix ] [ "${envPrefix}CGO_ENABLED=0 GOFLAGS=\"$GOFLAGS -ldflags=-linkmode=internal\" " ]
          old.preBuild;
    });
in
{
  # Only patch the cross GHC: `pkgs`'s `ghc9125` throws ("use buildPackages"), and
  # patching `pkgsBuildBuild`'s (a no-op there) would rebuild it instead of using the cache
  haskell = prev.haskell // {
    compiler =
      prev.haskell.compiler
      // lib.optionalAttrs isBuildPackages {
        ghc9125 =
          let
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
                  patches = [ ./patches/ghc-9.12-cross-stage0-host-libs.patch ];
                };
              in
              ghc.override { ghcSrc = src; };
          in
          patch_ghc prev.haskell.compiler.ghc9125;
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

  # `go generate` builds the pure-Go `mangen` helper with `CC=` unset
  git-lfs = fix_go_generate_link "CC= " prev.git-lfs;
  # `GOOS= GOARCH= go generate` builds traefik's generator for the build platform
  traefik = fix_go_generate_link "GOOS= GOARCH= " prev.traefik;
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
      # `scheds/vmlinux/arch/riscv/vmlinux-*.h` lacks `struct sugov_cpu` and
      # `struct sugov_policy`, so `bpf_core_field_*`/`BPF_CORE_READ` on those
      # types fail to compile even behind `bpf_core_type_exists`. Return 0 on
      # riscv, matching the existing no-schedutil path
      postPatch = old.postPatch or "" + ''
        for f in scheds/rust/scx_lavd/src/bpf/power.bpf.c scheds/experimental/scx_mavd/src/bpf/power.bpf.c; do
          substituteInPlace "$f" \
            --replace-fail \
              $'static u64 read_schedutil_rate_limit_ns(s32 cpu)\n{' \
              $'static u64 read_schedutil_rate_limit_ns(s32 cpu)\n{\n#if defined(__TARGET_ARCH_riscv)\n\treturn 0;\n#else' \
            --replace-fail \
              $'\treturn delay_ns;\n}' \
              $'\treturn delay_ns;\n#endif\n}'
        done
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

  # Mercurial's Makefile runs `cargo rustc` itself (instead of `cargoBuildHook`), so:
  # Only `pkgs` needs this; let the mercurial in pkgsBuildBuild stay cached
  mercurial =
    if isPkgs then
      prev.mercurial.overrideAttrs (old: {
        env = (old.env or { }) // {
          # Cargo gets no `--target` and builds for x86_64; cc-rs then passes `-m64` to the
          # riscv64 gcc. Set `CARGO_BUILD_TARGET` (the setup hook already sets the linker)
          CARGO_BUILD_TARGET = prev.stdenv.hostPlatform.rust.rustcTargetSpec;
          # PyO3 can't run the riscv64 Python to detect it; pass its version
          PYO3_CROSS_PYTHON_VERSION = prev.python3Packages.python.pythonVersion;
        };
        postPatch = old.postPatch or "" + ''
          # With a target, cargo writes to `rust/target/<triple>/release`, but
          # setup.py hard-codes `rust/target/release`; patch it to include the target
          substituteInPlace setup.py \
            --replace-fail \
              "rusttargetdir = os.path.join('rust', 'target', 'release')" \
              'rusttargetdir = os.path.join("rust", "target", os.environ.get("CARGO_BUILD_TARGET", ""), "release")'
        '';
      })
    else
      prev.mercurial;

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

  # PostgreSQL's `configure.ac` uses `AC_PATH_PROG(NM, nm)` instead of
  # `AC_CHECK_TOOL`, so it misses the target-prefixed `nm` when cross-compiling;
  # `libpq_check.pl` also checks `-x $nm_path`, so pass the full path
  libpq =
    if isPkgs then
      prev.libpq.overrideAttrs (old: {
        configureFlags = old.configureFlags or [ ] ++ [
          "ac_cv_path_NM=${lib.getExe' prev.stdenv.cc.bintools "${prev.stdenv.cc.targetPrefix}nm"}"
        ];
      })
    else
      prev.libpq;

  # gnulib's `lib/open.c` calls `close(fd)` without including `<unistd.h>`,
  # failing under GCC 16 with `-Wimplicit-function-declaration`
  nano =
    if isPkgs then
      prev.nano.overrideAttrs (old: {
        postPatch = old.postPatch or "" + ''
          substituteInPlace lib/open.c \
            --replace-fail "#include <sys/types.h>" $'#include <sys/types.h>\n#include <unistd.h>'
        '';
      })
    else
      prev.nano;

  # `configure.ac` runs `AC_RUN_IFELSE` for `armv82-a+dotprod` and
  # `armv8-a+crypto` test checks without a cross-compiling fallback
  valgrind =
    if isPkgs then
      prev.valgrind.overrideAttrs (old: {
        postPatch = old.postPatch or "" + ''
          substituteInPlace configure.ac \
            --replace-fail \
              $'ac_have_armv82_dotprod_feature=no\nAC_MSG_RESULT([no])\n])' \
              $'ac_have_armv82_dotprod_feature=no\nAC_MSG_RESULT([no])\n], [\nac_have_armv82_dotprod_feature=no\nAC_MSG_RESULT([no])\n])' \
            --replace-fail \
              $'ac_have_armv8_crypto=no\nAC_MSG_RESULT([no])\n])' \
              $'ac_have_armv8_crypto=no\nAC_MSG_RESULT([no])\n], [\nac_have_armv8_crypto=no\nAC_MSG_RESULT([no])\n])'
        '';
      })
    else
      prev.valgrind;

  # `lief`'s Python bindings fail to cross-compile because nanobind's CMake
  # `FindPython` cannot find target `Python_INCLUDE_DIRS` / `Development.Module`.
  # `nodejs-slim` only uses the C/C++ library; override here instead of globally
  # so `python3Packages.lief` (which accesses `.py`) stays intact
  nodejs-slim_26 =
    if isPkgs then
      prev.nodejs-slim_26.override {
        lief = prev.lief.override { withPython = false; };
      }
    else
      prev.nodejs-slim_26;
}
