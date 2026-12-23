{
  config,
  const,
  lib,
  machineConfigs,
  mylib,
  ...
}:
{
  nix.buildMachines =
    lib.mapAttrsToList
      (
        name: cfg:
        lib.mkMerge [
          (mylib.mkBuildMachineCfg { inherit config const machineConfigs; } name)
          # Only offload riscv64; non-native builders emulate it with binfmt_misc and qemu-user
          { systems = [ "riscv64-linux" ]; }
          cfg
        ]
      )
      {
        Proteus-NUC = {
          maxJobs = 2; # Default 1, remote builder's max-job
          speedFactor = 3; # NOTE: signed integer, default 1
        };
        Proteus-Desktop.maxJobs = 2;
        Proteus-NixOS-0 = { };
        Proteus-NixOS-1 = { };
        Proteus-NixOS-7.maxJobs = 2;
      };
}
