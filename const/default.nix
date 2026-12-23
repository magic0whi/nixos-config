{
  lib,
  pkgs,
  mylib,
  nixosConfigurations,
  darwinConfigurations,
  inputs,
  ...
}:
mylib.evalMerge { } [
  (import (inputs.nixos-secrets + "/const.nix"))
  rec {
    username = "proteus";
    nixosStateVersion = "26.05";
    darwinStateVersion = 7;
    githubUsername = "magic0whi";

    timeZone = "Asia/Hong_Kong";

    monospace = {
      name = "Iosevka Nerd Font Mono";
      package = pkgs.nerd-fonts.iosevka;
    };

    # Public Keys that can be used to login to all my PCs, Macbooks, and servers.
    #
    # Since its authority is so large, we must strengthen its security:
    # 1. The corresponding private key must be:
    #    1. Generated locally on every trusted client via:
    #      ```bash
    #      # KDF: bcrypt with 256 rounds, takes 2s on Apple M2:
    #      # Passphrase: digits + letters + symbols, 12+ chars
    #      ssh-keygen -t ed25519 -a 256 -C "ryan@xxx" -f ~/.ssh/xxx`
    #      ```
    #    2. Never leave the device and never sent over the network.
    # 2. Or just use hardware security keys like Yubikey/CanoKey.
    sshAuthorizedKeys = lib.singleton "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHBAm5d2IeApyfv8zLb7IMpex7wVHkCV86ztON7HFTkn openpgp:0xB17F9ED3";
    gitSigningKey = "73EDF7A727CC3B5F329863DBFC4881A7361DF34E";
    # Use an [A]uthenticate subkey, run `gpg --list-secret-keys --with-keygrip` to show its keygrip
    gpgKeygrip = [ "94BDB192359497927D5AA4AC76D238BA1BFEFE57" ];

    catppuccin = {
      flavor = "mocha";
      accent = "pink";
    };

    storagePath = "/mnt/storage/data";
    storage2Path = "/mnt/storage/data2";

    backupTimes = {
      forgejo = "02:00";
      paperless = "02:15";
      psql = "02:20";
      restic = "03:00";
    };

    workspaces = [
      "0other"
      "1terminal"
      "2browser"
      "3chat"
      "4gaming"
      "5music"
      "6file"
      "7design"
      "8vm"
      "9"
    ];

    sb = {
      api = {
        listen = "127.0.0.1";
        port = 9091;
      };
      # DNS rules ordered before this get real IPs; rules ordered after it only see non-A/AAAA queries
      dnsFakeIpPri = 0.20 * 2000;
      fakeIpCfg = [
        {
          server = "FakeIP";
          query_type = [
            "A"
            "AAAA"
          ];
        }
        # Suppress HTTPS/SVCB records for FakeIP-managed domains so clients cannot bypass FakeIP via ipv4hint/ipv6hint or ECH
        {
          action = "predefined";
          rcode = "NOERROR";
          query_type = [
            "HTTPS"
            "SVCB"
          ];
        }
      ];
      # NOTE: domain match rules should AFTER the sniff rule
      routeSniffPri = 0.19 * 2000;
      ruleSetCfg = {
        urlPrefix = "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/sing";
        defaultCfg = {
          type = "remote";
          format = "binary";
          http_client = "Custom";
        };
      };
    };
    syncthing = ./syncthing.nix; # Usage: imports = [ const.syncthing ];

    disko = import ./disko.nix lib;

    mkDefaultResticCfg = import ./restic.nix lib username backupTimes.restic;

    browserExts = import ./browser.nix lib;
    chromePolicies = import ./chrome-policies.nix lib browserExts.chrome;
  }
  rec {
    nixCache = rec {
      hostname = "Proteus-Desktop";
      url = "https://nix-cache.${hostname}.s3-pub.${domain}";
      publicKey = "${hostname}.s3.${domain}-1:IxrRwk4uC5ittHeG9menkuajABnrX9cboEWwZz/m4+E=";
    };

    domain = "proteus.eu.org";
    cloudDomain = "proteus11451.online";
    networking = import ./networking.nix {
      inherit
        lib
        mylib
        nixosConfigurations
        darwinConfigurations
        ;
    };
  }
]
