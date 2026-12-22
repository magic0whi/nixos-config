{
  # NOTE: The `nix.settings`'s `max-jobs` and `cores` only cover local builds.
  # The daemon lets every client override `max-jobs` and `cores` (lix/libstore/daemon.cc),
  # and Proteus-VF2 sends `cores = 0`. stdenv then falls back to `nproc`, which
  # follows the CPU affinity, so pinning the daemon to one CPU caps the parallelism
  # for remote builds too.
  systemd.services.nix-daemon.serviceConfig.CPUAffinity = "1";
}
