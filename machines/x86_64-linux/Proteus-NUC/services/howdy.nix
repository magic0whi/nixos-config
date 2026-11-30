{
  config,
  lib,
  pkgs,
  ...
}:
let
  gpgpu_cfg = config.hardware.nvidia.compute;
in
{
  services.howdy = {
    enable = true;
    package =
      if gpgpu_cfg.enable then
        pkgs.howdy.override {
          python3 = pkgs.python3.override {
            packageOverrides = _: prev: {
              dlib = prev.dlib.override {
                dlib =
                  (pkgs.dlib.override {
                    # Pin to the driver's maximum CUDA version. The NUC's 595.112.07 driver reports
                    # CUDA 13.2; nixpkgs defaults to 13.4, whose PTX the driver cannot JIT
                    # (CUDA error 222: "the provided PTX was compiled with an unsupported toolchain").
                    # see `nvidia-smi | rg 'CUDA Version'` and
                    # `nix eval --raw .#nixosConfigurations.Proteus-NUC.pkgs.cudaPackages.cudaMajorMinorVersion`
                    cudaPackages = pkgs.cudaPackages_13_2.override {
                      config = pkgs.config // {
                        cudaCapabilities = [ "8.6" ]; # RTX 3070 Laptop GPU is sm_86
                      };
                    };
                    cudaSupport = true;
                  }).overrideAttrs
                    (old: {
                      # dlib does not add the NVIDIA driver runpath itself.
                      nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.autoAddDriverRunpath ];
                      NIX_BUILD_CORES = toString gpgpu_cfg.buildCores;
                    });
              };

              # Its test suite imports dlib and initializes the CNN detector, which
              # requires a GPU that the Nix build sandbox does not have.
              face-recognition = prev.face-recognition.overridePythonAttrs (_: {
                doCheck = false;
                pythonImportsCheck = [ ];
              });
            };
          };
        }
      else
        pkgs.howdy;
    # Default "required". "sufficient" lets a recognized face unlock directly
    control = "sufficient";

    settings = {
      core.use_cnn = gpgpu_cfg.enable;
      # The IR camera is natively 640x360; avoid the default downscale to 320.
      video.max_height = 360;
    };
  };

  # With default Howdy first, a correct password still waits for the face
  # recognition time out. Run the password check first and move Howdy just
  # before `deny`, so it only scans when the password was empty or wrong.
  security.pam.services = lib.mkMerge (
    map (name: { ${name}.rules.auth.howdy.order = config.security.pam.services.${name}.rules.auth.deny.order - 50; }) [
      "login"
      "polkit-1"
      "sudo"
    ]
  );

  # Polkit PAM authentication runs in polkit-agent-helper@.service, whose
  # upstream unit sets PrivateDevices=yes and only allows /dev/null.
  # Ref: https://github.com/NixOS/nixpkgs/issues/483867#issuecomment-3897207420
  systemd.services."polkit-agent-helper@".serviceConfig = {
    # The real device nodes cannot be re-added by DeviceAllow, so PrivateDevices
    # must be disabled; DevicePolicy=strict still limits access to the listed nodes.
    PrivateDevices = false;
    DeviceAllow = [
      "/dev/video2 rw"
    ]
    ++ lib.optionals gpgpu_cfg.enable [
      "char-nvidia rw"
      "char-nvidiactl rw"
      "char-nvidia-uvm rw"
    ];
  };

  # If enrollment or unlocking reports black frames in dim rooms, enable the
  # IR emitter, then run `sudo linux-enable-ir-emitter configure` once:
  # services.linux-enable-ir-emitter = {
  #   enable = true;
  #   device = "video2";
  # };
}
