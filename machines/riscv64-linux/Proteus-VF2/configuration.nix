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
    wire.name = "br0";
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
        # - With GRO on, incoming packets are merged into large frames. To forward
        #   them out the other port, the kernel has to split them up and checksum
        #   every frame again in software, all on the one core handling <out-iface>'s RX.
        #   That core hit its limit at ~640 Mbps.
        # - With GRO off: bridged iperf3 644 -> 938 Mbps; VF2's own traffic still reaches ~925 Mbps
        GenericReceiveOffload = false;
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
      networkConfig.DHCP = "yes";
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
  ## BEGIN sing-box.nix
  # Since VF2 is now under a sing-box gateway, don't autostart
  systemd.services.sing-box.wantedBy = lib.mkForce [ ];
  ## END sing-box.nix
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
  # END u-boot.nix
}
