# GPU: PowerVR Rogue BXE-4-32, driven by the vendor kernel's `pvrsrvkm` (DDK 1.19).
# nixpkgs' Mesa has no driver for it (upstream `powervr` only supports newer DDKs and
# GPUs), so GLES goes through Imagination's Mesa 22.1 fork (`mesa-pvr`), a glvnd EGL
# vendor and GBM backend that hands rendering to the blob (`img-gpu-powervr`)
{ pkgs, ... }:
{
  nixpkgs.overlays = [
    (final: _: {
      img-gpu-powervr = final.callPackage ./_pkgs/img-gpu-powervr.nix { };
      mesa-pvr = final.callPackage ./_pkgs/mesa-pvr.nix { };
    })
  ];

  hardware.graphics.extraPackages = with pkgs; [
    img-gpu-powervr
    mesa-pvr
  ];
  environment.systemPackages = with pkgs; [
    img-gpu-powervr # Vendor self-tests: `rgx_compute_test`, `ocl_unit_test`, `pvrdebug`
    clinfo
    vulkan-tools # `vulkaninfo`, `vkcube`
    mesa-demos # `eglinfo`, `es2_info`
    kmscube
    glmark2 # `glmark2-es2-drm`
  ];
  # Console before kmscon starts (fbcon). Only the monitor's EDID 1080p60 (148.5 MHz)
  # passes `inno_hdmi`'s pixel-clock table; the GTF mode this also adds is rejected
  boot.kernelParams = [ "video=HDMI-A-1:1920x1080@60" ];
  # kmscon ignores `video=` and takes the monitor's preferred mode (4K30 here)
  services.kmscon.config.mode = "1920x1080@60";
}
