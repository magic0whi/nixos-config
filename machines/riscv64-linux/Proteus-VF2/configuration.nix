{
  config,
  const,
  lib,
  mylib,
  mySecrets,
  pkgs,
  ...
}:
let
  inherit (config.networking) hostName;
in
{
  vars.hostAddrs.${hostName} = {
    easytier = {
      ipv4 = "10.0.0.11/24";
      ipv6 = "fdfe:dcba:9877::11/64";
    };
    wire = {
      name = "br0";
      regHost = false;
      ipv4 = builtins.head config.systemd.network.networks."40-br0".address;
    };
  };
  ## BEGIN network.nix
  # Transparent bridge: end0 (to the router) and end1 (devices) share one L2
  # segment, so devices behind VF2 still get DHCPv4 and IPv6 RAs.
  systemd.network = {
    links."10-gmac" = {
      matchConfig.Driver = "st_gmac";
      # Only the first matching .link applies, so repeat 99-default.link's policies (end0/end1 are onboard names)
      linkConfig = {
        NamePolicy = "keep kernel database onboard slot path";
        AlternativeNamesPolicy = "database onboard slot path mac";
        MACAddressPolicy = "persistent";
        # The JH7110 GMACs run their DMA in threshold mode, so stmmac has no TX checksum offload and no TSO.
        # - Plain GRO: frames forwarded across br0 must be re-segmented and checksummed in software on the
        #   ingress port's RX core, capping the bridge at ~620 Mbps.
        # - GRO off: the bridge reaches ~930 Mbps, but VF2's own (sing-box gateway) receive drops to ~440 Mbps.
        # - GRO + fraglist GRO (rx-gro-list): forwarded aggregates are split back along their original frame
        #   boundaries, so both reach ~930 Mbps.
        GenericReceiveOffload = true;
        GenericReceiveOffloadList = true;
      };
    };
    netdevs."20-br0".netdevConfig = {
      Kind = "bridge";
      Name = "br0";
      MACAddress = const.macAddrs.${hostName}.end0; # so the router keeps VF2's lease
    };
    networks."30-br0-ports" = {
      matchConfig.Name = "end0 end1";
      networkConfig = {
        Bridge = "br0";
        LinkLocalAddressing = "no"; # VF2's addresses live on br0
      };
    };
    networks."40-br0" = {
      matchConfig.Name = "br0";
      # Static: LAN clients use VF2 as their gateway and DNS server
      address = [
        "192.168.1.23/24"
        "fe80::23/64"
      ];
      gateway = [ "192.168.1.1" ];
      DHCP = "no";
      networkConfig.IPv6AcceptRA = true;
      linkConfig.RequiredForOnline = "routable";
    };
  };
  ## END network.nix
  ## BEGIN easytier.nix
  # The U74 cores lack AES instructions; ChaCha20 is ~2x faster than the default AES-GCM
  services.easytier.instances.main.extraSettings.flags.encryption_algorithm = "chacha20";
  ## END easytier.nix
  ## BEGIN nix.nix
  # The U74 cores lack the hypervisor (H) extension, so there's no /dev/kvm, but NixOS's default system-features still
  # list `kvm`; builders' features are advertised to clients (`mylib.mkBuildMachineCfg`), so drop it
  nix.settings.system-features = lib.mkForce [
    "benchmark"
    "big-parallel"
    # "nixos-test" # tests still run under TCG, just slowly
  ];
  ## END nix.nix
  ## BEGIN sing-box-gateway.nix
  networking.firewall = {
    # 53: resolved's stub for LAN clients (Desktop got this from BIND)
    allowedTCPPorts = [
      53
      2080
    ];
    allowedUDPPorts = [ 53 ];
  };
  # For split DNS
  services.resolved.settings.Resolve.DNSStubListenerExtra = [ config.vars.hostAddrs.${hostName}.wire.ipv4NoCidr ];
  # lib.mkForce to prevent merge
  # services.sing-box.settings = lib.mkForce {
  #   _secret = "/var/lib/sing-box/debug-config.json";
  #   quote = false;
  # };
  services.sing-box.settings = lib.mkForce (
    import (mylib.relToRoot "modules/common/_sing-box-client") {
      inherit
        config
        lib
        mylib
        const
        mySecrets
        pkgs
        ;
      isRouter = true;
    }
  );
  # Ref: https://wiki.archlinux.org/title/Sysctl#Change_TCP_keepalive_parameters
  boot.kernel.sysctl = {
    # CAKE adds per-packet CPU overhead; throughput under routing/sing-box is CPU-bound
    "net.core.default_qdisc" = "fq_codel";

    # Default 7,500,000; raising to 16 MiB can help Nextcloud/Syncthing/WAN-ish transfers
    "net.core.rmem_max" = 16 * 1024 * 1024;
    "net.core.wmem_max" = 16 * 1024 * 1024;

    "net.ipv4.tcp_keepalive_intvl" = 10; # Default: 75s Probe every 10 seconds
    "net.ipv4.tcp_keepalive_probes" = 6; # Default: 9. Drop connection after 6 failed probes
    "net.ipv4.tcp_keepalive_time" = 60; # Default: 7200s (2 hrs). Start probing after 60 seconds of idle
  };
  ## END sing-box-gateway.nix
  # BEGIN u-boot.nix
  boot = {
    loader = {
      systemd-boot.enable = false; # VF2 use U-Boot
      # Each distinct kernel + initrd takes ~83 MiB of the 511 MiB `/boot`; the
      # default of 20 generations fills it
      generic-extlinux-compatible.configurationLimit = 4;
    };
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200"
      "earlycon=sbi"
    ];
  };
  # Write an explicit `FDT` line to extlinux.conf instead of relying on the vendor U-Boot's `fdtfile`
  hardware.deviceTree.name = "starfive/jh7110-starfive-visionfive-2-v1.3b.dtb";
  # Add a test extlinux entry
  # The GMACs have TX checksum offload and TSO (`dma_cap`), but the DT's `snps,force_thresh_dma_mode` makes stmmac drop
  # TX COE, and with it TSO. Only helps traffic VF2 itself sends (sing-box proxied flows); kernel-forwarded packets are
  # unaffected. EXPERIMENTAL: StarFive's reason for forcing threshold mode is unknown, watch for TX timeouts.
  # Device-tree overlays can't delete properties, so patch the built DTB instead
  specialisation.gmac-store-and-forward.configuration =
    { config, pkgs, ... }:
    {
      hardware.deviceTree.dtbSource = pkgs.runCommand "dtbs-gmac-store-and-forward" { nativeBuildInputs = [ pkgs.dtc ]; } ''
        cp -r ${config.hardware.deviceTree.kernelPackage}/dtbs $out
        chmod -R u+w $out
        for node in /soc/ethernet@16030000 /soc/ethernet@16040000; do
          fdtput -d $out/${config.hardware.deviceTree.name} $node snps,force_thresh_dma_mode
        done
      '';
    };
  # END u-boot.nix
}
