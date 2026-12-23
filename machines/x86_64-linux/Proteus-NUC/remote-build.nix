{
  config,
  const,
  machineConfigs,
  mylib,
  ...
}:
{
  nix.buildMachines =
    let
      mk = mylib.mkBuildMachineCfg { inherit config const machineConfigs; };
    in
    [
      (
        mk "Proteus-NixOS-7"
        // {
          systems = [ "aarch64-linux" ];
          maxJobs = 4;
        }
      )
      (mk "Proteus-VF2" // { systems = [ "riscv64-linux" ]; })
      (
        mk "Proteus-MBP14M4P"
        // {
          systems = [ "aarch64-darwin" ];
          maxJobs = 12;
          # nix-darwin has no `nix.sshServe`; see `modules/darwin/nix-ssh-serve.nix`
          sshUser = const.username;
        }
      )
    ];
}
