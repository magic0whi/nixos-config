{
  # NixOS's Configuration for Remote Building / Distributed Building
  # Each client lists its builders in machines/<system>/<host>/remote-build.nix, using `mylib.mkBuildMachineCfg`
  #
  # Related Docs:
  #   1. https://nix.dev/manual/nix/2.36/advanced-topics/distributed-builds.html
  #   2. https://nixos.wiki/wiki/Distributed_build
  #
  ####################################################################

  # set local's max-job to 0 to force remote building (disable local building)
  # nix.settings.max-jobs = 0;
  # NOTE:
  # - Nix always prefer build remotely, the job is built locally only if no remote is free.
  #   Ref: https://github.com/NixOS/nix/issues/2589
  nix.distributedBuilds = true;
  # Useful when the builder has a faster internet connection
  nix.extraOptions = "builders-use-substitutes = true";
}
