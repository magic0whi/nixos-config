{
  config,
  const,
  lib,
  pkgs,
  ...
}:
{
  nix.settings.system-features = [ "gccarch-x86-64-v4" ];
  # Lanzaboote ignores `boot.loader.systemd-boot.memtest86`, so run lzbt, then install a signed memtest86+ and its
  # entry. lzbt only garbage-collects EFI/nixos and EFI/Linux, so EFI/memtest86 survives.
  system.build.installBootLoader = lib.mkForce (
    let
      esp = config.boot.loader.efi.efiSysMountPoint;
      keys = "${config.boot.lanzaboote.pkiBundle}/keys/db/db";
    in
    pkgs.writeShellScript "install-bootloader-memtest86" ''
      set -euo pipefail
      # For `install` and `cat`
      export PATH=${lib.makeBinPath [ pkgs.coreutils ]}:$PATH

      ${config.boot.loader.external.installHook} "$@"

      ${pkgs.coreutils}/bin/install -d ${esp}/EFI/memtest86 ${esp}/loader/entries

      ${pkgs.sbsigntool}/bin/sbsign --key ${keys}.key --cert ${keys}.pem \
        --output ${esp}/EFI/memtest86/memtest.efi ${pkgs.memtest86plus.efi}

      cat > ${esp}/loader/entries/memtest86.conf <<EOF
      title Memtest86+
      efi /EFI/memtest86/memtest.efi
      sort-key z_memtest86
      EOF
    ''
  );
  vars.hostAddrs.${config.networking.hostName} = {
    easytier = {
      ipv4 = "10.0.0.2/24";
      ipv6 = "fdfe:dcba:9877::2/64";
    };
    # NOTE: Through we can use `enp46s0 = {}`, but I configured networkd-dispatcher which utilize the *.wire attribute
    wire.name = "enp46s0";
  };
  services.sing-box.generateMobileConfig.enable = true;
  # Since NUC is now under a sing-box gateway, don't autostart
  systemd.services.sing-box.wantedBy = lib.mkForce [ ];
  services.networkd-dispatcher.rules.restart-sing-box.onState = lib.mkForce [ ];

  environment.systemPackages = with pkgs; [ bpftrace ]; # powerful tracing tool, ref: https://github.com/bpftrace/bpftrace
  ## BEGIN zfs.nix
  networking.hostId = "5736070c"; # ZFS requires this
  ## END zfs.nix
  ## BEGIN hardware.nix
  # boot.extraModulePackages = [config.boot.kernelPackages.qc71_laptop];
  boot.kernelParams = [
    # Limit ZFS ARC to 8 GiB
    "zfs.zfs_arc_max=${toString (8 * 1024 * 1024 * 1024)}"

    "i915.mitigations=off"

    # Spectre v1 swapgs barriers stay off (user->kernel disabled)
    "mitigations=auto,no_user_kernel,no_user_user,no_guest_guest,no_cross_thread"
    # `eIBRS` + `PBRSB`: hardware, ~0% normal overhead
    "spectre_v2=eibrs"
    # BHI SW loop: few % typical, ~5–12% in syscall/DB benchmarks; let BHI/Host-from-VM
    # protection only on VM exit, 0% outside VM exit
    "spectre_bhi=vmexit"
    # SSB and Spectre-v2-user: ~0% baseline, opt-in via `prctl` (no baseline cost;
    # browsers/secrets can still opt in)
    "spectre_v2_user=prctl"
    # SSBD MSR only toggles for processes that explicitly opt in via `prctl()`
    "spec_store_bypass_disable=prctl"
    # ITS stays unmitigated. Cost: `on`: ~1–3%; `vmexit`: 0% on this CPU (`vmexit`
    # is a no-op on `06_8DH` because eIBRS guest/host isolation is unaffected)
    "indirect_target_selection=vmexit"
    # GDS stays off. Cost: ~5–7% geomean on Tiger Lake, up to ~20–39% on AVX2/AVX-512
    # gather workloads
    "gather_data_sampling=off"

    "bgrt_disable"
    # "quiet"
  ];

  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
    intel-compute-runtime-legacy1
  ];
  ## END hardware.nix
  ## START thunderbolt.nix
  services.hardware.bolt.enable = true;
  ## END thunderbolt.nix
  ## BEGIN easytier.nix
  services.easytier.instances.main.settings.peers =
    lib.singleton "udp://${const.networking.allHostAddrs.Proteus-Desktop.wire.ipv4NoCidr}";
  ## END easytier.nix
  boot.kernelPackages = pkgs.linuxPackagesFor (
    pkgs.linuxKernel.kernels.linux_latest.override {
      argsOverride =
        let
          # Pin 7.2.15: external monitor stays black after DPMS off on 6.18, and ZFS 2.4.4 is marked broken on 7.3.
          version = "7.2.15";
        in
        {
          inherit version;
          modDirVersion = lib.versions.pad 3 version;
          src = pkgs.fetchurl {
            url = "mirror://kernel/linux/kernel/v${lib.versions.major version}.x/linux-${version}.tar.xz";
            sha256 = "1aq931l3mn0a3yix7qmkxnr1vxzw9c4afk2wxg57r4sc6bbv3xnh"; # from nixpkgs ed2b227^
          };
        };
    }
  );
}
