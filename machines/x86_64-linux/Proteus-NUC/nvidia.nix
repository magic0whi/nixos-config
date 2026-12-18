{
  config,
  const,
  lib,
  pkgs,
  ...
}:
{
  boot.blacklistedKernelModules = [ "nova_core" ];
  boot.extraModprobeConfig = ''
    # Work around external USB-C DP Alt Mode monitor (C340SCA) wedging after DPMS off
    # (0=upstream, 1=skip D3 on shutdown, 2=skip D3, 3=keep DP link alive, 4=keep stream active & blank planes)
    options nvidia-modeset dp_sink_no_d3=4
  '';
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    dynamicBoost.enable = true;
    open = true;
    package =
      let
        base = config.boot.kernelPackages.nvidiaPackages.stable;
      in
      base
      // {
        open = base.open.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./_nvidia-open-dp-sink-no-d3.patch ];
        });
      };
    sync = true;
    compute =
      let
        # The current NUC's driver only supports CUDA 13.2 (2026-11-30); nixpkgs
        # defaults to a newer toolkit whose PTX the driver cannot JIT (CUDA error
        # 222: "the provided PTX was compiled with an unsupported toolchain"). Build
        # only sm_86 for the RTX 3070.
        # See `nvidia-smi | rg 'CUDA Version'` and
        # `nix eval --raw .#nixosConfigurations.Proteus-NUC.pkgs.cudaPackages.cudaMajorMinorVersion`
        cudaPackages = pkgs.cudaPackages_13_2.override {
          config = pkgs.config // {
            cudaCapabilities = [ "8.6" ];
          };
        };
      in
      {
        enable = true;
        cudaPackages = cudaPackages;
        onnxruntime = pkgs.onnxruntime.override {
          cudaPackages = cudaPackages;
          cudaSupport = true;
          ncclSupport = false;
          tensorrtSupport = false;
        };
      };

    powerManagement = {
      enable = true;
      finegrained = true;
    };
    prime =
      let
        # "0001:02:03.4" to "PCI:2@1:3:4", in which the order is "PCI:bus@domain:device:func"
        to_nixos_bus_id =
          pci_ids:
          let
            hex_to_int = hex: toString (lib.fromHexString hex);

            colon_splited = lib.splitString ":" pci_ids;

            dot_splited = lib.splitString "." (lib.last colon_splited);
          in
          builtins.concatStringsSep ":" [
            "PCI"
            "${hex_to_int (builtins.elemAt colon_splited 1)}@${hex_to_int (builtins.head colon_splited)}"
            "${hex_to_int (builtins.head dot_splited)}"
            "${hex_to_int (lib.last dot_splited)}"
          ];
      in
      {
        # NOTE: It's unnecessary to use sync.enable for hybrid laptop since it only affect Xorg server related configs
        # Ref (search for keyword `syncCfg.enable`):
        # https://github.com/NixOS/nixpkgs/blob/6c9a78c09ff4d6c21d0319114873508a6ec01655/nixos/modules/hardware/video/nvidia.nix#L508
        intelBusId = to_nixos_bus_id const.iGpuPciIds;
        nvidiaBusId = to_nixos_bus_id const.dGpuPciIds;
        offload = {
          enable = true;
          enableOffloadCmd = true;
        };
      };
  };
  services.udev.extraRules = ''
    # Consistent device paths for specific cards
    KERNEL=="card*", KERNELS=="${const.iGpuPciIds}", SUBSYSTEM=="drm", SUBSYSTEMS=="pci", SYMLINK+="dri/${const.iGpuSymName}"
    KERNEL=="card*", KERNELS=="${const.dGpuPciIds}", SUBSYSTEM=="drm", SUBSYSTEMS=="pci", SYMLINK+="dri/${const.dGpuSymName}"
  '';

}
