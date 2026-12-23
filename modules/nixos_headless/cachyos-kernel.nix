{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];
  # Clang + ThinLTO. Hydra only caches ZFS for `latest` and `latest-lto`, not the -x86_64-vN variants
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto;
  # CachyOS-patched OpenZFS; nixpkgs' `zfs` lags behind new kernels
  boot.zfs.package = lib.mkIf (config.boot.supportedFilesystems.zfs or false) config.boot.kernelPackages.zfs_cachyos;
}
