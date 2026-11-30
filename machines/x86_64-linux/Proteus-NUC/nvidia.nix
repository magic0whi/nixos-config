{
  lib,
  const,
  pkgs,
  ...
}:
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

  options.hardware.nvidia = {
    sync = lib.mkEnableOption "Whether nVIDIA GPU is used exclusively" // {
      default = true;
    };
    compute = {
      enable = lib.mkEnableOption "CUDA compute for system services" // {
        default = true;
      };
      # The job is memory heavy, better pre-build manually in limited cores beforehand.
      # compute=.#nixosConfigurations.Proteus-NUC.config.hardware.nvidia.compute
      # cuda="$compute.cudaPackages"
      # nix build --no-link --max-jobs 1 --cores 8 \
      #   "$cuda.cudnn" \
      #   "$cuda.cudnn-frontend" \
      #   "$cuda.libcublas" \
      #   "$cuda.libcurand" \
      #   "$cuda.libcufft" \
      #   "$cuda.cuda_cudart" \
      #   "$cuda.cuda_nvcc" \
      #   "$compute.onnxruntime"
      cudaPackages = lib.mkOption {
        type = lib.types.raw;
        readOnly = true; # The set is a derived, driver-pinned
        description = "CUDA package set shared by services, pinned to the driver's maximum CUDA version.";
      };
      # `onnxruntime` is the C++ library; the Python wheel just does the unpack job.
      onnxruntime = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = "onnxruntime built with CUDA, shared by services.";
      };
    };
  };

  config = {
    hardware.nvidia.compute = {
      cudaPackages = cudaPackages;
      onnxruntime = pkgs.onnxruntime.override {
        cudaPackages = cudaPackages;
        cudaSupport = true;
        ncclSupport = false;
        tensorrtSupport = false;
      };
    };

    boot.blacklistedKernelModules = [ "nova_core" ];
    services.xserver.videoDrivers = [ "nvidia" ];
    hardware.nvidia = {
      dynamicBoost.enable = true;
      open = true;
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
              domain = hex_to_int (builtins.head colon_splited);
              bus = hex_to_int (builtins.elemAt colon_splited 1);

              dot_splited = lib.splitString "." (lib.last colon_splited);
              device = hex_to_int (builtins.head dot_splited);
              func = hex_to_int (lib.last dot_splited);
            in
            "PCI:${bus}@${domain}:${device}:${func}";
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
  };
}
