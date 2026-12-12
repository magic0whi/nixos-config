{ lib, ... }: {
  options.hardware.nvidia = {
    sync = lib.mkEnableOption "Whether nVIDIA GPU is used exclusively";
    compute = {
      enable = lib.mkEnableOption ''
        CUDA compute for system services

        Note: The job is memory heavy, better pre-build manually in limited
        cores beforehand.

        ```bash
        compute=.#nixosConfigurations.Proteus-NUC.config.hardware.nvidia.compute
        cuda="$compute.cudaPackages"
        nix build --no-link --max-jobs 1 --cores 8 \
          "$cuda.cudnn" \
          "$cuda.cudnn-frontend" \
          "$cuda.libcublas" \
          "$cuda.libcurand" \
          "$cuda.libcufft" \
          "$cuda.cuda_cudart" \
          "$cuda.cuda_nvcc" \
          "$compute.onnxruntime"
        ```
      '';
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
}
