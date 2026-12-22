# Imagination's prebuilt PowerVR Rogue (BXE-4-32) user-space for the JH7110, from
# StarFive's SDK. Matches the vendor kernel's `pvrsrvkm` (DDK 1.19)
#
# - `out`: OpenCL and Vulkan ICDs, the user-space services and debug tools. The
#   `*_PVR_MESA` GLES libraries and `libpvr_dri_support.so` are only loaded by
#   StarFive's forked Mesa (`-Dgallium-drivers=pvr`)
# - `firmware`: the GPU firmware `pvrsrvkm` requests at probe
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  libdrm,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "img-gpu-powervr";
  version = "1.19.6345021";

  src = fetchurl {
    url = "https://media.githubusercontent.com/media/starfive-tech/soft_3rdpart/b60da16be1b36453aa46599889c28310fd148fb8/IMG_GPU/out/img-gpu-powervr-bin-${finalAttrs.version}.tar.gz";
    hash = "sha256-ncryCEsT5ZxOUKSiiPXeVvjp7mMWJ6PoGFkWdb9hMRo=";
  };
  sourceRoot = "img-gpu-powervr-bin-${finalAttrs.version}/target";

  outputs = [
    "out"
    "firmware"
  ];

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    libdrm
    (lib.getLib stdenv.cc.cc)
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true; # Prebuilt and already stripped

  installPhase = ''
    runHook preInstall

    install -Dm644 -t $firmware/lib/firmware lib/firmware/rgx.*

    mkdir -p $out/lib
    for f in usr/lib/*; do
      case "$(basename "$f")" in
        libvulkan* | libOpenCL.so* | libGLESv2.so* | libGLESv1_CM.so*)
          # Skip the generic-name aliases (`libvulkan.so*`, `libOpenCL.so*`, `libGLESv2.so*`, `libGLESv1_CM.so*`):
          # they would shadow nixpkgs' vulkan-loader, ocl-icd and libglvnd from `/run/opengl-driver/lib`
          ;;
        *) cp -P "$f" $out/lib/ ;;
      esac
    done

    mkdir -p $out/bin
    for f in usr/local/bin/*; do
      # Only the ELF tools: the rest are Python/shell scripts for offline log parsing
      if isELF "$f"; then
        install -Dm755 -t $out/bin "$f"
      fi
    done

    # The shipped ICD files name bare sonames; point them into the store instead
    install -Dm644 <(<<< "$out/lib/libPVROCL.so.1") $out/etc/OpenCL/vendors/IMG.icd
    mkdir -p $out/share/vulkan/icd.d
    substitute etc/vulkan/icd.d/icdconf.json $out/share/vulkan/icd.d/powervr_icd.json \
      --replace-fail '"libVK_IMG.so"' "\"$out/lib/libVK_IMG.so.1\""

    runHook postInstall
  '';

  meta = {
    description = "PowerVR Rogue GPU user-space driver and firmware for the StarFive JH7110";
    homepage = "https://github.com/starfive-tech/soft_3rdpart/tree/JH7110_VF2_6.12_v6.0.0/IMG_GPU";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "riscv64-linux" ];
  };
})
