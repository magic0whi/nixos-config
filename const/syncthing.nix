# This files share between NixOS modules and Home Manager Modules
args@{
  const,
  mySecrets,
  config,
  lib,
  pkgs,
  ...
}:
let
  osConfig = args.osConfig or { };
  hostname = osConfig.networking.hostName or config.networking.hostName;
  isNixOSModule = osConfig == { };

  device = rec {
    # Filter out self
    darwins.Proteus-MBP14M4P.id = "UF2KT6R-ISVDLBM-UJW3JKP-YZJTOES-7K55HS2-IGPE5MQ-OO4D6HK-LZRSLAE";
    # Before filter
    _desktops = darwins // {
      Proteus-NUC.id = "3P2RWV6-RQMHBFS-L3Z5JTF-O6HOR66-7INJZNM-XW3WUSG-XCIB454-UITNPAF";
    };
    desktops = lib.filterAttrs (n: _: n != hostname) _desktops;
    servers = lib.filterAttrs (n: _: n != hostname) {
      Proteus-Desktop.id = "DFKVKXA-MHOUCDP-2DXEZGE-VUGGQXP-MRQCOZL-BOOBXAV-4IDSU26-B3GOUAF";
    };
    mobiles = {
      LGE-AN00.id = "T2V6DJB-243NJGD-5B63LUP-DSLNFBD-U72KGD2-AZVTIHL-HEUMBTI-HAVD7A2";
      "Redmi Note 5".id = "V3BFX3M-H4RJSCS-DZ6XQIM-3T5JK2V-KPYKGPD-HUV5UMG-PQA52BH-MYOFIAR";
    };
  };

in
{
  sops.secrets."${hostname}/syncthing.priv.pem" = lib.mkMerge [
    (lib.optionalAttrs isNixOSModule { restartUnits = [ "syncthing.service" ]; })
    {
      sopsFile = mySecrets.${hostname}."syncthing.priv.pem.sops";
      format = "binary"; # Required when loading raw files instead of yaml/json structures
      # sops-nix does not have restartUnits for home manager
      # https://github.com/ryantm/agenix/issues/84
      # TIP: set `systemd.user.services.<name>.Unit.X-Restart-Triggers` instead
      # restartUnits = ["syncthing-init.service" "syncthing.service"];
    }
  ];
  # The HM `sops-nix.service` is only wanted by `graphical-session-pre.target`, so at login it can lose the race against
  # `syncthing.service`, whose key-copy step then fails and leaves `syncthing-init.service` (Requires=) dead
  systemd.user.services = lib.mkIf (!isNixOSModule && pkgs.stdenv.hostPlatform.isLinux) {
    syncthing.Unit = {
      After = [ "sops-nix.service" ];
      Wants = [ "sops-nix.service" ];
    };
  };
  services.syncthing = lib.mkMerge [
    (lib.optionalAttrs isNixOSModule {
      openDefaultPorts = true;
      group = "storage"; # Not work for a LDAP group
    })
    {
      enable = true;
      # nix run nixpkgs#syncthing -- generate --config myconfig/"
      key = config.sops.secrets."${hostname}/syncthing.priv.pem".path;
      cert = mySecrets.${hostname}."syncthing.pub.pem";
      settings = {
        options.urAccepted = -1; # Decline anonymous usage reporting (-1 = declined, 0 = undecided, >0 = accepted version)
        options.stunServers = map (h: "${h}:3478") const.networking.stunServers.udp;
        devices = device.mobiles // device.desktops // device.servers;
        folders =
          let
            all = builtins.attrNames config.services.syncthing.settings.devices;
            desktops = builtins.attrNames device.desktops;
            servers = builtins.attrNames device.servers;

            prefix = "${
              config.home.homeDirectory or (throw "Are you forget to add corresponding entires for server") + "/Proteus"
            }";
          in
          lib.mkMerge [
            (lib.mkIf (!isNixOSModule) {
              Secrets = {
                path = lib.mkDefault "${prefix + "/Secrets"}";
                devices = desktops;
              };
            })
            (lib.mkIf (builtins.elem hostname (builtins.attrNames device._desktops)) {
              Projects-Ref = {
                path = lib.mkDefault "${prefix + "/Projects-Ref/"}";
                devices = desktops;
              };
            })
            (lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
              Games = {
                path = lib.mkDefault "${prefix + "/Games"}";
                devices = lib.subtractLists (builtins.attrNames device.darwins) desktops ++ servers;
              };
            })
            {
              Documents = {
                path = lib.mkDefault "${prefix + "/Documents"}";
                devices = all;
              };
              Statistics = {
                path = lib.mkDefault "${prefix + "/Statistics"}";
                devices = all;
              };
              KeePassXC = {
                path = lib.mkDefault "${prefix + "/KeePassXC"}";
                devices = all;
              };
              Pictures = {
                path = lib.mkDefault "${prefix + "/Pictures"}";
                devices = all;
              };
              Projects = {
                path = lib.mkDefault "${prefix + "/Projects"}";
                devices = desktops ++ servers;
              };
            }
          ];
      };
    }
  ];
}
