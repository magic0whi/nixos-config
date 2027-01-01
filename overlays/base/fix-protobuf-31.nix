# Clang 23 rejects dereferencing a null pointer in constexpr `&*has_bits.begin()` on an empty initializer_list
_final: prev: {
  protobuf_31 =
    if prev.stdenv.cc != null && prev.stdenv.cc.isClang then
      prev.protobuf_31.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/google/protobuf/has_bits.h \
            --replace-fail 'Copy(has_bits_, &*has_bits.begin(), has_bits.size());' \
            'Copy(has_bits_, has_bits.begin(), has_bits.size());'
        '';
      })
    else
      prev.protobuf_31;
}
