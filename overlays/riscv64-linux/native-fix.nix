{ lib }:
_: prev:
let
  skip_python_checks =
    python:
    python.override {
      packageOverrides = _: pyprev: {
        # numpy's test suite is pointless under qemu-user
        numpy = pyprev.numpy.overridePythonAttrs (_: {
          doCheck = false;
        });
        # pycairo's test suite writes a file named with invalid UTF-8 (`\xff\xff\xff`);
        # the builder's `utf8only` ZFS datasets reject that
        pycairo = pyprev.pycairo.overridePythonAttrs (old: {
          disabledTests = (old.disabledTests or [ ]) ++ [ "test_fspaths" ];
        });
      };
    };
  # Helper to skip tests through postPatch
  skip_tests =
    script: pkg:
    pkg.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + script;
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
  # qemu-user returns ENOPROTOOPT for IPV6_MULTICAST_IF and breaks these timing-sensitive event-loop tests
  libuv = skip_tests ''
    sed -i \
      -e '/TEST_ENTRY.*(loop_stop)/d' \
      -e '/TEST_ENTRY.*(shutdown_eof)/d' \
      -e '/udp_multicast_interface6/d' \
      test/test-list.h
  '' prev.libuv;
  # The builder's ZFS datasets normalize filenames to NFD (`normalization=formD`).
  # Git's tests assume a normalization-preserving filesystem: t0050's
  # TODO tests unexpectedly pass, and t7527's Unicode fsmonitor test fails
  git = prev.git.overrideAttrs (old: {
    preInstallCheck = (old.preInstallCheck or "") + ''
      disable_test t0050-filesystem
      disable_test t7527-builtin-fsmonitor 'Unicode nfc'
    '';
  });
  # Node's test suite creates filenames with invalid UTF-8 / lone surrogate
  # bytes; the builder's utf8only ZFS datasets reject them with EILSEQ
  nodejs-slim_24 = prev.nodejs-slim_24.overrideAttrs (old: {
    checkFlags = map (
      flag: if lib.hasPrefix "CI_SKIP_TESTS=" flag then flag + ",test-fileurltopathbuffer,test-fs-readdir-ucs2" else flag
    ) (old.checkFlags or [ ]);
  });
}
