{
  config,
  lib,
  mylib,
  const,
  mySecrets,
  pkgs,
  ...
}:
let
  hostname = config.networking.hostName;
in
{
  services.scx-loader.config.default_mode = "Server";
  ## BEGIN hardware.nix
  boot.kernelParams = [
    # Limit ZFS ARC to 8 GiB
    "zfs.zfs_arc_max=${toString (8 * 1024 * 1024 * 1024)}"

    # All attack vectors off; future-proof equivalent of mitigations=off. Protects
    # against local untrusted userspace/container code escalating to kernel memory onl
    "mitigations=auto,no_user_kernel,no_user_user,no_guest_host,no_guest_guest,no_cross_thread"

    # SSB and Spectre-v2-user: ~0% baseline, opt-in via `prctl` (no baseline cost;
    # browsers/secrets can still opt in)
    "spectre_v2_user=prctl"
    # ~0%, SSBD MSR only toggles for processes that explicitly opt in via `prctl()`
    "spec_store_bypass_disable=prctl"
    # Optional; verify after boot that spectre_v2 stays "Vulnerable" (no retpoline)
    # and shows "IBPB: conditional; STIBP: conditional".
  ];
  ## END hardware.nix
  ## BEGIN network.nix
  vars.hostAddrs.${hostname} = {
    easytier = {
      ipv4 = "10.0.0.3/24";
      ipv6 = "fdfe:dcba:9877::3/64";
    };
    wire = {
      name = "enp4s0";
      regHost = false;
      ipv4 = builtins.head config.systemd.network.networks."10-wire".address;
      # NOTE: link-local address can't cross network
      # ipv6 = lib.last config.systemd.network.networks."10-wire".address;
    };
  };
  systemd.network.networks."10-wire" = {
    inherit (config.vars.hostAddrs.${hostname}.wire) name;
    address = [
      "192.168.1.20/24"
      "fe80::20/64"
    ];
    gateway = [ "192.168.1.1" ];
    DHCP = "no";
    networkConfig.IPv6AcceptRA = true;
  };
  ## END network.nix
  ## BEGIN hardware.nix
  boot.initrd.availableKernelModules = lib.optional config.boot.initrd.systemd.network.enable "r8169";
  # hybrid have VAProfileVP9Profile0 support
  hardware.graphics.extraPackages = [ (pkgs.intel-vaapi-driver.override { enableHybridCodec = true; }) ];
  environment.systemPackages = [ pkgs.smartmontools ];
  ## END hardware.nix
  ## BEGIN sing-box-gateway.nix
  networking.firewall.allowedTCPPorts = [ 2080 ];
  # For split DNS
  services.resolved.settings.Resolve.DNSStubListenerExtra = [ config.vars.hostAddrs.${hostname}.wire.ipv4NoCidr ];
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
      # Disable FakeIP-only mode as I run hostapd on this machine
      # isServer = true;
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
  ## BEGIN zfs.nix
  networking.hostId = "953b2f69"; # ZFS requires this
  ## END zfs.nix
  ## BEGIN systemd_tmpfiles.nix
  # systemd.tmpfiles.settings = {
  #   # Setgid so new files inherit group; give rw to group members
  #   "00-create-data-share"."${const.storagePath}/share".d = {group = "storage"; mode = "2775";};
  #   # Even with setgid, services may create files with restrictive umasks. Lock in permissions with default ACLs
  #   # TIP: You may change type to `A+` to recursively modify exists dirs/files' ACLs
  #   # TIP: Run `getfacl /path` to show rule list
  #   "01-acl-data-share-default"."${const.storagePath}/share"."a+".argument = "d:g:storage:rwX";
  #   "01-acl-data-share"."${const.storagePath}/share".a.argument = "g:storage:rwX";
  # };
  ## END systemd_tmpfiles.nix
}
