# Clang 23's -Weverything enables -Wlifetime-safety-*-suggestions, which fails GSL tests under -Werror
_final: prev: {
  microsoft-gsl =
    if prev.stdenv.cc != null && prev.stdenv.cc.isClang then
      prev.microsoft-gsl.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace tests/CMakeLists.txt --replace-fail "-Werror" ""
        '';
      })
    else
      prev.microsoft-gsl;
}
