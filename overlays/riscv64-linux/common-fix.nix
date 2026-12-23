# Applied to every VF2 variant, native and cross: works around riscv64 test failures
# and the builders' ZFS datasets (`utf8only`, `normalization=formD`)
{ lib }:
_: prev:
let
  skip_python_checks =
    python:
    python.override {
      packageOverrides = _: pyprev: {
        # numpy's test suite can't run while cross-compiling and is pointless
        # under QEMU, so every variant skips it.
        numpy = pyprev.numpy.overridePythonAttrs (_: {
          doCheck = false;
        });
        # pycairo's test suite writes a
        # file named with invalid UTF-8 (`\xff\xff\xff`); the builder's `utf8only`
        # ZFS datasets reject that, so skip that test when tests run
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
  # The builder's ZFS datasets normalize filenames to NFD (`normalization=formD`).
  # Git's tests assume a normalization-preserving filesystem: t0050's
  # TODO tests unexpectedly pass, and t7527's Unicode fsmonitor test fails
  git = prev.git.overrideAttrs (old: {
    preInstallCheck =
      (old.preInstallCheck or "")
      + lib.optionalString (old.doInstallCheck or false) ''
        disable_test t0050-filesystem
        disable_test t7527-builtin-fsmonitor 'Unicode nfc'
      '';
  });
  # Node's test suite creates filenames with invalid UTF-8 / lone surrogate
  # bytes; the builder's utf8only ZFS datasets reject them with EILSEQ
  nodejs-slim_24 = prev.nodejs-slim_24.overrideAttrs (old: {
    checkFlags =
      if old.doCheck or false then
        map (
          flag: if lib.hasPrefix "CI_SKIP_TESTS=" flag then flag + ",test-fileurltopathbuffer,test-fs-readdir-ucs2" else flag
        ) (old.checkFlags or [ ])
      else
        old.checkFlags or [ ];
  });
}
