{ config, const, ... }:
{
  # NixOS's Configuration for Remote Building / Distributed Building
  #
  # Related Docs:
  #   1. https://github.com/NixOS/nix/issues/7380
  #   2. https://nixos.wiki/wiki/Distributed_build
  #   3. https://github.com/NixOS/nix/issues/2589
  #
  ####################################################################

  # set local's max-job to 0 to force remote building (disable local building)
  # nix.settings.max-jobs = 0;
  nix.distributedBuilds = true;
  # NOTE:
  # - Nix always prefer build remotely, the job is built locally only if no remote is free.
  # - To make use of the local machine's high-performance CPU, do not set remote builder's maxJobs too high.
  nix.buildMachines =
    let
      mk_build_machines = hostname: {
        # Log in to the builder's restricted `nix.sshServe` user (`nix-ssh`, forced to
        # `nix-daemon --stdio`) with this machine's own SSH host key, so no personal key
        # has to live here. The builder authorizes the key from `const.networking.knownHosts`
        # (`modules/services/nix-ssh-serve.nix`)
        hostName = with const.networking.allHostAddrs.${hostname}; easytier.ipv6NoCidr or easytier.ipv4NoCidr or hostname;
        sshUser = "nix-ssh";
        sshKey = builtins.head config.sops.age.sshKeyPaths;
        protocol = "ssh-ng";
        systems = [
          "x86_64-linux"
          # Non-native arch will be emulated using binfmt_misc and qemu-user
          "aarch64-linux"
          "riscv64-linux"
        ];
        # all available system features are poorly documentd here:
        # https://github.com/NixOS/nix/blob/e503ead/src/libstore/globals.hh#L673-L687
        supportedFeatures = [
          "benchmark"
          "big-parallel"
          "kvm"
        ];
      };
    in
    [
      (
        mk_build_machines "Proteus-NUC"
        // {
          maxJobs = 2; # Default 1, remote builder's max-job
          speedFactor = 3; # NOTE: signed integer, default 1
        }
      )
      (mk_build_machines "Proteus-Desktop" // { maxJobs = 2; })
    ]
    ++
      map mk_build_machines
        # (builtins.genList (i: "Proteus-NixOS-${toString i}") 7)
        (
          map (i: "Proteus-NixOS-${toString i}") [
            0
            1
          ]
        );
  # optional, useful when the builder has a faster internet connection than yours
  nix.extraOptions = "builders-use-substitutes = true";
}
