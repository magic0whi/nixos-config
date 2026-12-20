{ inputs, mylib }:
{
  common =
    let
      common = "modules/common";
    in
    {
      base = map mylib.relToRoot [
        "modules/vars/forward-auth-services.nix"
        "modules/vars/host-addrs.nix"

        "${common}/debug.nix"
        "${common}/easytier.nix"
        "${common}/misc.nix"
        "${common}/nix.nix"
        "${common}/secrets.nix"
        "${common}/shell.nix"
      ];
      baseOverlays = with inputs; [
        helix.overlays.default
        llm-agents.overlays.shared-nixpkgs
        magpie.overlays.default
        deploy-rs.overlays.default
        (_final: prev: {
          # https://github.com/serokell/deploy-rs/issues/413 (`--remote-build` fails on Lix)
          deploy-rs = prev.deploy-rs // {
            deploy-rs = prev.deploy-rs.deploy-rs.overrideAttrs (old: {
              patches = (old.patches or [ ]) ++ [ ../pkgs/patches/deploy-rs-copy-plain-drv.patch ];
            });
          };
          inherit (inputs.thinkorswim-flake.legacyPackages.${prev.stdenv.hostPlatform.system}) thinkorswim;
          # Take sing-box (and matching cronet-go) from mainline nixpkgs, pinned to 1.14.10
          sing-box = nixpkgs-mainline.legacyPackages.${prev.stdenv.hostPlatform.system}.sing-box.overrideAttrs (
            finalAttrs: prevAttrs: {
              version = "1.14.10";
              src = prevAttrs.src.override {
                tag = "v${finalAttrs.version}";
                hash = "sha256-4o0TyKvWvWUemtue4zj5fPYaBIEOINosQoa96U3mREE=";
              };
              vendorHash = "sha256-m75QKJWYsIJxxUIShwAnDXHu2NDW2SURQUBQjvR0GJo=";
            }
          );
        })
      ];
      seat = map mylib.relToRoot [
        "${common}/fonts.nix"
        "${common}/niks3-auto-upload.nix"
        "${common}/packages.nix"
        "${common}/sing-box-client-mobile.nix"
        "${common}/sing-box-client.nix"
        "${common}/ssh.nix"
      ];
      # NOTE: For cloud VM's only, todo, rearrange to extract really common used
      # e.g. traefik, nix-ssh-serve, prometheus,
      services =
        let
          services = "modules/services";
        in
        map mylib.relToRoot [
          "${services}/authelia-online.nix"
          "${services}/garage.nix"
          "${services}/nix-ssh-serve.nix"
          "${services}/prometheus-exporters.nix"
          "${services}/sing-box.nix"
          "${services}/traefik.nix"
        ];
    };

  nixos =
    let
      headless = "modules/nixos_headless";
      gui = "modules/nixos_gui";
    in
    {
      base =
        (with inputs; [
          disko.nixosModules.disko
          impermanence.nixosModules.default
          lix-module.nixosModules.default
          sops-nix.nixosModules.sops
        ])
        ++ map mylib.relToRoot [
          "modules/vars/hm-firewall.nix"

          "${headless}/easytier.nix"
          "${headless}/impermanence.nix"
          "${headless}/launchd-stub.nix"
          "${headless}/misc.nix"
          "${headless}/sssd.nix"
          "${headless}/systemd-resolved.nix"
        ];

      seat = {
        tui = [
          inputs.lanzaboote.nixosModules.default
          inputs.niks3.nixosModules.niks3-auto-upload
        ]
        ++ map mylib.relToRoot [
          "${headless}/binfmt.nix"
          "${headless}/fhs.nix"
          "${headless}/fonts.nix"
          "${headless}/krnl-compat.nix"
          "${headless}/packages.nix"
          "${headless}/power-mgmt.nix"
          "${headless}/scx-loader.nix"
          "${headless}/secureboot.nix"
          "${headless}/zfs.nix"

          "${gui}/kmscon.nix"

          # Not all machines needs:
          # "${headless}/remote-build.nix"
        ];

        gui =
          (with inputs; [ noctalia-greeter.nixosModules.default ])
          ++ map mylib.relToRoot [
            "${gui}/bluetooth.nix"
            "${gui}/chromium.nix"
            "${gui}/peripherals.nix"
            "${gui}/pipewire.nix"
            "${gui}/security.nix"
            "${gui}/steam.nix"
            "${gui}/wayland.nix"
          ];

        guiOverlays = [
          inputs.noctalia-greeter.overlays.default
        ]
        ++ [ (import (mylib.relToRoot "modules/overlays/nixpaks") inputs.nixpak) ];
      };
    };

  darwin =
    with inputs;
    [
      lix-module.darwinModules.default
      sops-nix.darwinModules.sops
      niks3.darwinModules.niks3-auto-upload
    ]
    ++ map mylib.relToRoot [ "modules/darwin" ];

  hm = {
    common =
      let
        headless = "modules/common_hm_headless";
        gui = "modules/common_hm_gui";
      in
      {
        base =
          (with inputs; [ catppuccin.homeModules.catppuccin ])
          ++ map mylib.relToRoot [
            "modules/vars_hm/hm-firewall.nix"

            "${headless}/helix"
            "${headless}/hm.nix"
            "${headless}/misc.nix"
            "${headless}/shell.nix"
          ];

        seat =
          with inputs;
          [
            sops-nix.homeModules.sops
            noctalia.homeModules.default
            nixvim.homeModules.nixvim
          ]
          ++ map mylib.relToRoot [
            "${headless}/ai"
            "${headless}/cloud-providers.nix"
            "${headless}/dev-env.nix"
            "${headless}/rclone.nix"
            "${headless}/git.nix"
            "${headless}/gpg.nix"
            "${headless}/nix.nix"
            "${headless}/nvim"
            "${headless}/packages.nix"
            "${headless}/ssh.nix"
            "${headless}/syncthing.nix"
            "${headless}/zellij.nix"
            # "${headless}/debug.nix"

            "${gui}/agy.nix"
            "${gui}/anki.nix"
            "${gui}/chrome.nix"
            "${gui}/firefox.nix"
            "${gui}/ghostty.nix"
            "${gui}/keepassxc.nix"
            "${gui}/magpie.nix"
            "${gui}/misc.nix"
            "${gui}/mpv.nix"
            "${gui}/packages.nix"
            "${gui}/pdf-reader.nix"
          ];
      };

    nixos =
      let
        headless = "modules/nixos_hm_headless";
        gui = "modules/nixos_hm_gui";
      in
      map mylib.relToRoot [
        "${headless}/impermanence.nix"
        "${headless}/udiskie.nix"

        "${gui}/fcitx5.nix"
        "${gui}/theming.nix"
        "${gui}/misc.nix"
        "${gui}/niri"
        "${gui}/noctalia.nix"
        "${gui}/obs-studio.nix"
        "${gui}/packages.nix"
        "${gui}/xdg.nix"
      ];

    darwin = [ inputs.omniwm-nix.homeManagerModules.default ] ++ map mylib.relToRoot [ "modules/darwin_hm" ];
  };
}
