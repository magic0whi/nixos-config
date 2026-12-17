{
  lib,
  nixosConfigurations,
  darwinConfigurations,
  mylib,
  ...
}:
let
  custom_module =
    (lib.evalModules {
      modules = [
        (
          { config, lib, ... }:
          import (mylib.relToRoot "modules/vars/host-addrs.nix") {
            inherit config lib;
            isGlobal = true;
          }
        )
        {
          config.vars.hostAddrs = lib.mapAttrs (
            name: host:
            lib.mapAttrs (
              _: nic:
              removeAttrs nic (
                [
                  "ipv4NoCidr"
                  "ipv6NoCidr"
                  "hasIpv4"
                  "hasIpv6"
                ]
                ++ lib.optional (!nic.hasIpv4) "ipv4"
                ++ lib.optional (!nic.hasIpv6) "ipv6"
              )
            ) (host.config.vars.hostAddrs.${name} or { })
          ) (nixosConfigurations // darwinConfigurations);
        }
        (mylib.relToRoot "modules/vars/forward-auth-services.nix")
        {
          config.vars.forwardAuthServices = lib.mkMerge (
            lib.mapAttrsToList (_: host: host.config.vars.forwardAuthServices or [ ]) (nixosConfigurations // darwinConfigurations)
          );
        }
        (
          { config, ... }:
          {
            options.utils = {
              findFirstHostBySubdomain = lib.mkOption {
                type = with lib.types; functionTo (nullOr str);
                default =
                  sub:
                  lib.findFirst (
                    hostname:
                    lib.any (nic: builtins.elem sub nic.subdomains.A || builtins.elem sub nic.subdomains.AAAA) (
                      builtins.attrValues config.vars.hostAddrs.${hostname}
                    )
                  ) null (builtins.attrNames config.vars.hostAddrs);
                description = ''
                  Function that returns the first hostname containing the specified subdomain, or null if not found.
                '';
                readOnly = true;
              };
              findAllHostContains = lib.mkOption {
                type = with lib.types; functionTo (nullOr (listOf str));
                default =
                  sub:
                  builtins.filter (
                    hostname:
                    lib.any (
                      nic: lib.any (a: lib.hasInfix sub a) nic.subdomains.A || lib.any (aaaa: lib.hasInfix sub aaaa) nic.subdomains.AAAA
                    ) (builtins.attrValues config.vars.hostAddrs.${hostname})
                  ) (builtins.attrNames config.vars.hostAddrs);
                description = ''
                  Function that returns the all the hostname containing the specified keyword in subdomains.
                '';
                readOnly = true;
              };
            };
          }
        )
      ];
    }).config;
in
{
  caddyPort = 8080;

  soaSerial = 2026112100;
  knownHosts =
    let
      github = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      proteus-desktop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJla2bgFUIxlMyfqiS/BIxkFXFiIh4dhjjOvWzHnr6IL root@Proteus-Desktop";
    in
    {
      "github.com" = github;
      "ssh.github.com" = github;
      "codeberg.org" = "codeberg.org ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIVIC02vnjFyL+I4RHfvIGNtOgJMe769VTF1VR4EB3ZB";
      Proteus-MBP14M4P = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC+ekT5jrD2KuLEqVeIASQ9A/VaBcrCE7xfcBqxsWbQ8";
      Proteus-NUC = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGkreuZakzaKdfQL+YNAvcr6WRsIz5c3eoFcK3NAUmLu root@Proteus-NUC";
      Proteus-Desktop = proteus-desktop;
      "git.proteus.eu.org" = proteus-desktop;
      Proteus-NixOS-0 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILPzkXcoNKVwa5D6am4Bj5FVG+J/5NmsinoH53jrMRyk root@Proteus-NixOS-0";
      Proteus-NixOS-1 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII80bJtMayIRRUVSkiGOXYLteLvklt87+kMymtdGf5uG root@Proteus-NixOS-1";
      Proteus-NixOS-2 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIVazVbDJxjH0WybYKi8S/F3ayuMTSR4J8pE3+P5b0UW root@Proteus-NixOS-2";
      Proteus-NixOS-3 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICBc2FHRdBSGVrPsV59fwOFdzG2IEq9ie3izjrZMuBVN root@Proteus-NixOS-3";
      Proteus-NixOS-4 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB0Bdxey7Haq4Dq8dsIgOsizXKZULcy2cxS8jPLWYQXW root@Proteus-NixOS-4";
      Proteus-NixOS-5 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM4HhAK7+aEJ4R6ULKwWEuC0JUbcPVaUXdc6r2Djt+Mw root@Proteus-NixOS-5";
      Proteus-NixOS-6 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINb0VlP8HOXCVDLqm5vOWMcZjMibxyyTdD5e0gxriPBJ root@Proteus-NixOS-6";
      Proteus-VF2 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMe/s65Y4Y37mNafanUiW1Wm789FTzqfgtJFnrH1pZlO root@Proteus-VF2";
    };

  allHostAddrs = custom_module.vars.hostAddrs;
  # Services protected by Authelia forward-auth, hosts have these subdomains will be allowed forwardedHeaders in Traefik
  forwardAuthServices = lib.unique custom_module.vars.forwardAuthServices;
  inherit (custom_module.utils) findFirstHostBySubdomain findAllHostContains;

  libvirtNetCidr = "192.168.122.0/24";

  cloudNodes = map (i: "Proteus-NixOS-${toString i}") [
    0
    1
    2
    3
    4
    5
    6
  ];

  dockerIP = "172.17.0.1";

  # Shared STUN servers (all on default port 3478; excludes `turn.cloudflare.com`
  # and `global.turn.twilio.com` what would leak browser WebRTC TURN traffic).
  stunServers = {
    # RFC 5780 (CHANGED-ADDRESS/OTHER-ADDRESS) servers listed first for Syncthing's `go-stun` NAT discovery.
    udp = [
      # RFC 5780
      "stun.miwifi.com"
      "stun.voip.aebc.com"
      "stun.voipbuster.com"
      "stun.internetcalls.com"
      "stun.voipstunt.com"
      "stun.epygi.com"
      "stun.uls.co.za"

      # RFC 5389
      # "stun.chat.bilibili.com" # inside geosite-pcdn, which is being blocked
      "stun.hot-chilli.net"
      "stun.voys.nl"
    ];
    tcp = [
      "stun.hot-chilli.net"
      "stun.fitauto.ru"
      "stun.voip.blackberry.com"
      "stun.radiojar.com"
    ];
    udpV6 = [
      "stun.225284.xyz"
      "stun.hot-chilli.net"
    ];
  };
}
