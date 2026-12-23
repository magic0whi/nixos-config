{ lib, ... }:
{
  # OCI boots Arm guests at EL1 without nested virtualization ("kvm: HYP mode not available", no /dev/kvm), but
  # NixOS's default system-features still list `kvm`, so Nix would accept kvm-requiring builds here and fail them.
  nix.settings.system-features = lib.mkForce [
    "benchmark"
    "big-parallel"
    # "nixos-test" # tests still run under TCG, just slowly
    # Ampere Altra (Neoverse N1) is ARMv8.2-A
    "gccarch-armv8-a"
    "gccarch-armv8.1-a"
    "gccarch-armv8.2-a"
  ];
}
