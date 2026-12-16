{ inputs, pkgs, ... }:
{
  disko.imageBuilder =
    let
      # Use plain nixpkgs, not `pkgs.buildPackages`, so the VF2 overlays don't
      # force rebuild pipewire, gtk4, and qemu, etc. out of cache
      builderPkgs = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.buildPlatform.system};
    in
    {
      enableBinfmt = true;
      # Build the riscv64 image (`system.build.diskoImages`) in a native x86_64 VM; binfmt
      # runs the riscv64 bootloader install. The defaults come from the (cross) system
      # pkgs, which would cross-build a riscv64 qemu (with SDL, ibus, ...) and that failed in ibus.
      pkgs = builderPkgs;
      kernelPackages = builderPkgs.linuxPackages;
    };
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/mmc-SD16G_0x000001d1";
    # Raw image size; holds the 8G swapfile. Grow root to the card after flashing
    imageSize = "16G";
    content = {
      type = "gpt";
      # Write StarFive's SDK firmware (U-Boot 2021.10 SPL + OpenSBI/U-Boot payload) so
      # the card boots in SD boot mode. nixos-hardware's mainline U-Boot 2026.10 SPL
      # fails here with `spl: partition error` / `Error: -38`. Runs for real disks
      # (nixos-anywhere, disko-install) and in the `diskoImages` VM
      postCreateHook =
        let
          fetchFirmware =
            name: hash:
            pkgs.fetchurl {
              url = "https://github.com/starfive-tech/VisionFive2/releases/download/JH7110_VF2_6.12_v6.0.0/${name}";
              inherit hash;
            };
        in
        ''
          dd if=${fetchFirmware "u-boot-spl.bin.normal.out" "sha256-IZzQhg8W/7d1tRvbqLtGVDOWKIrFdKSPIxJd9/Zzks0="} of=/dev/disk/by-partlabel/disk-main-spl conv=fsync
          dd if=${fetchFirmware "visionfive2_fw_payload.img" "sha256-CJ0ZC/9NjtzFXq9C+qevL6fdo2CABoSQ8xvSVE6pGMQ="} of=/dev/disk/by-partlabel/disk-main-uboot conv=fsync
        '';
      # StarFive's SD card layout (same as their sdcard.img and nixos-hardware's
      # sd-image): SPL at sector 4096, U-Boot at 8192 with StarFive's U-Boot type GUID
      partitions = {
        spl = {
          priority = 1;
          type = "2E54B353-1271-4842-806F-E436D6AF6985";
          start = "4096s";
          size = "2M";
        };
        uboot = {
          priority = 2;
          type = "5B193300-FC78-40CD-8002-E86C45580B47";
          start = "8192s";
          size = "4M";
        };
        boot = {
          priority = 3;
          size = "512M";
          type = "C12A7328-F81F-11D2-BA4B-00A0C93EC93B";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            extraArgs = [
              "-F32"
              "-nBOOT"
            ];
            mountOptions = [
              "umask=0077"
              "utf8" # supersedes iocharset
              # "iocharset=utf8" # Prevents character encoding issues
              # Keeps long filenames intact while preserving short-name compatibility for picky UEFI firmware or Windows dual-boot tools
              "shortname=mixed"
              # "errors=remount-ro"
              "discard"
            ];
          };
        };
        root = {
          # NOTE 100% partition has very low priority,
          # ref: https://github.com/nix-community/disko/blob/115e5211780054d8a890b41f0b7734cafad54dfe/lib/types/gpt.nix#L116
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [ "-f" ]; # Override existing partition
            # mountpoint = "/btrfs-root";
            subvolumes = {
              # I no longer prefer btrfs subvolume naming convention
              "/rootfs" = {
                mountpoint = "/";
                mountOptions = [
                  "discard=async"
                  "compress=zstd"
                  "noatime"
                ];
              };
              "/nix" = {
                mountpoint = "/nix";
                mountOptions = [
                  "discard=async"
                  "compress=zstd"
                  "noatime"
                ];
              };
              "/home" = {
                mountpoint = "/home";
                mountOptions = [
                  "discard=async"
                  "compress=zstd"
                  "noatime"
                ];
              };
              "/persistent" = {
                mountpoint = "/persistent";
                mountOptions = [
                  "discard=async"
                  "compress=zstd"
                ];
              };
              "/swap" = {
                mountpoint = "/.swapvol";
                swap.hibernate-test.size = "8G";
                mountOptions = [
                  "nodatacow"
                  "discard=async"
                  "noatime"
                ];
              };
            };
          };
        };
      };
    };
  };
}
