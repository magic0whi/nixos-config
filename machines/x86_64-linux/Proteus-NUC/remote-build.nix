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
    let
      mk = mylib.mkBuildMachineCfg { inherit config const machineConfigs; };
    in
    lib.singleton (
      mk "Proteus-Desktop"
      // {
        systems = [ "x86_64-linux" ];
        maxJobs = 2;
      }
    )
    # Low RAM: keep heavy builds (`big-parallel`, `nixos-test`, ...) off them
    ++
      map
        (
          host:
          mk host
          // {
            systems = [ "x86_64-linux" ];
            supportedFeatures = lib.filter (lib.hasPrefix "gccarch-") (mk host).supportedFeatures;
          }
        )
        [
          "Proteus-NixOS-0"
          "Proteus-NixOS-1"
        ]
    ++ [
      (
        mk "Proteus-NixOS-7"
        // {
          systems = [
            "aarch64-linux"
            "x86_64-linux"
          ];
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
