# Imagination's Mesa 22.1 fork for the DDK 1.19 blobs (`img-gpu-powervr`), with
# AOSC's patches (Icenowy/aosc-os-pvr `ddk119/mesa-ddk119`), as packaged by
# cwt-vf2/mesa-pvr-ddk119. Built to sit next to nixpkgs' Mesa:
# - glapi is renamed `libpvrglapi`,
# - EGL is a glvnd vendor (`pvr`),
# - GBM is a backend for the system `libgbm` (`<drm driver>_gbm.so`).
#
# So only PVR-specific files are installed:
# - `lib/{libEGL_pvr.so*,libpvrglapi.so*}`: EGL for GLES 1/2/3 through glvnd
# - `lib/dri/{pvr,starfive}_dri.so`: Gallium DRI driver, a shim over the blob's `libpvr_dri_support.so`
# - `lib/gbm/{pvr,starfive}_gbm.so`: `starfive` is the JH7110 display controller's DRM driver, so GBM on the display
#   device picks this backend
# - `lib/libpvr_mesa_wsi.so`: Vulkan WSI for the blob's `libVK_IMG.so`
{
  lib,
  stdenv,
  fetchurl,
  fetchgit,
  meson,
  ninja,
  pkg-config,
  python3,
  bison,
  flex,
  wayland-scanner,
  addDriverRunpath,
  libdrm,
  libgbm,
  libglvnd,
  expat,
  zlib,
  wayland,
  wayland-protocols,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "mesa-pvr";
  version = "22.1.7";

  src = fetchurl {
    url = "https://archive.mesa3d.org/older-versions/22.x/mesa-${finalAttrs.version}.tar.xz";
    hash = "sha256-2oOOss8R0OCNDplE9r1Nlph/3FnqKFb4xwoxqCs1XYk=";
  };

  aoscPatches = fetchgit {
    url = "https://github.com/Icenowy/aosc-os-pvr.git";
    rev = "99aec00aea23e1d9d87e54ee35d9c7571a72e949";
    sparseCheckout = [ "ddk119/mesa-ddk119/autobuild/patches" ];
    hash = "sha256-XI3CuVmBw2ze1rTJLv9eVN+mlT3uusguEmiOMFE5HmM=";
  };

  patches = [ ./mesa-pvr-glibc-call-once.patch ];

  # Applied in file-name order, like the PKGBUILD (`1003` reverts `0019`)
  postPatch = ''
    for p in "$aoscPatches"/ddk119/mesa-ddk119/autobuild/patches/*.patch; do
      echo "applying $(basename "$p")"
      patch -p1 --forward < "$p"
    done
    patchShebangs --build bin src
  '';

  depsBuildBuild = [ pkg-config ];
  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    # setuptools for the `distutils` shim: Mesa 22.1's mako check imports
    # `distutils.version`, removed in Python 3.12
    (python3.pythonOnBuildForHost.withPackages (ps: [
      ps.mako
      ps.setuptools
    ]))
    bison
    flex
    wayland-scanner
    addDriverRunpath
  ];
  buildInputs = [
    libdrm
    libgbm
    libglvnd
    expat
    zlib
    wayland
    wayland-protocols
  ];

  # Mesa 22.1 features: microsoft-clc, zlib, intel-clc
  mesonAutoFeatures = "disabled";
  # Only what differs from the defaults or must not depend on detection. Without X11
  # and with only `pvr`, the VDPAU/XvMC/VA/OMX/XA state trackers are off anyway
  mesonFlags = [
    # No X11; Wayland for a compositor
    (lib.mesonOption "platforms" "wayland")
    (lib.mesonOption "gallium-drivers" "pvr")
    (lib.mesonOption "vulkan-drivers" "pvr")
    (lib.mesonBool "glvnd" true)
    (lib.mesonOption "glvnd-vendor-name" "pvr")
    # Default `auto` picks DRI GLX for any Gallium driver, which then requires
    # X11 platform support
    (lib.mesonEnable "glx" false)
    # Default `auto`, required: fail at configure time rather than drop them
    (lib.mesonEnable "gbm" true)
    (lib.mesonEnable "shared-glapi" true)
    # Default `auto`, disable them so a library that shows up in the inputs doesn't switch them on
    (lib.mesonEnable "llvm" false)
    # Useless with the closed blob, whose allocations memcheck can't see anyway.
    (lib.mesonEnable "valgrind" false)
    (lib.mesonEnable "libunwind" false) # Only useful for debugging Mesa
    # Compresses Mesa's on-disk shader cache. The PVR driver passes shaders to
    # the blob's own compiler (libglslcompiler/libusc), so Mesa's cache never
    # sees them.
    (lib.mesonEnable "zstd" false)
    # The PVR driver hands rendering to the blob, so the Gallium HUD can't draw over it
    (lib.mesonEnable "lmsensors" false)
  ];

  # The rest (headers, pkg-config files, generic `libGLESv*`) duplicates or conflicts
  # with nixpkgs' Mesa and libglvnd
  postInstall = ''
    mkdir -p $TMPDIR/keep/lib
    mv $out/lib/{*pvr*,dri,gbm} $TMPDIR/keep/lib
    mv $out/share/glvnd/egl_vendor.d/50_pvr.json $TMPDIR/keep/

    rm -rf $out/*
    mkdir -p $out/lib $out/share/glvnd/egl_vendor.d

    mv $TMPDIR/keep/50_pvr.json $out/share/glvnd/egl_vendor.d/40_pvr.json
    mv $TMPDIR/keep/lib/* $out/lib/
    ln -s pvr_gbm.so $out/lib/gbm/starfive_gbm.so

    substituteInPlace $out/share/glvnd/egl_vendor.d/40_pvr.json \
      --replace-fail '"libEGL_pvr.so.0"' "\"$out/lib/libEGL_pvr.so.0\""
  '';

  # `pvr_dri.so` (hardlink of `starfive_dri.so`) dlopens the blob's `libpvr_dri_support.so`,
  # and the GBM backend dlopens `libpvrglapi.so.0`; both by bare name, found in `/run/opengl-driver/lib`
  postFixup = ''
    for f in $out/lib/{dri/pvr_dri.so,gbm/pvr_gbm.so,libEGL_pvr.so.0.0.0}; do
      addDriverRunpath "$f"
    done
  '';

  meta = {
    description = "Mesa 22.1 with the PowerVR DDK 1.19 Gallium shim, for the StarFive JH7110";
    homepage = "https://github.com/Icenowy/aosc-os-pvr/tree/master/ddk119/mesa-ddk119";
    license = lib.licenses.mit;
    platforms = [ "riscv64-linux" ];
  };
})
