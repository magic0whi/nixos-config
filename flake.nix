{
  description = "Proteus' nix configuration for NixOS & nix-darwin";
  inputs = {
    meta-flake.url = # One of
      "git+https://git.proteus.eu.org/proteus/meta-flake"
    # "path:/home/proteus/Proteus/Projects/OSS/meta-flake"
    ;
    nixpkgs.follows = "meta-flake/nixpkgs";
    flake-parts.follows = "meta-flake/flake-parts";
    # Take sing-box from a newer nixpkgs
    # nixpkgs-mainline.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "git+https://git.proteus.eu.org/proteus/home-manager";
      # The `follows` keyword in inputs is used for inheritance.
      # Here, `inputs.nixpkgs` of home-manager is kept consistent with the
      # `inputs.nixpkgs` of the current flake, to avoid problems caused by
      # different versions of nixpkgs dependencies.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-12-31
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    impermanence = {
      url = "github:nix-community/impermanence";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    nixpak = {
      url = "github:nixpak/nixpak";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "git+https://git.proteus.eu.org/proteus/nix-darwin/?ref=main";
      # url = "path:/Users/proteus/Proteus/Projects-Ref/nosync/nix-darwin";
      # url = "path:/home/proteus/Works-References/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    i915-sriov-dkms = {
      url = "github:strongtz/i915-sriov-dkms";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # `release` only advances once Hydra has built and cached the kernels. Don't override its nixpkgs: the CachyOS
    # patches are matched to it, and `overlays.pinned` relies on it for binary cache hits
    nix-cachyos-kernel = {
      url = "github:xddxdd/nix-cachyos-kernel/release";
      inputs.flake-parts.follows = "flake-parts";
    };
    # Pinned as of 2026-12-31
    niks3 = {
      url = "github:Mic92/niks3/v1.20.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-12-31
    noctalia = {
      url = "github:noctalia-dev/noctalia/v5.8.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-12-31
    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter/v1.7.3";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dns-nix = {
      url = "git+https://git.proteus.eu.org/proteus/dns.nix";
      # url = "path:/home/proteus/Proteus/Projects-Ref/nosync/dns.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    NixVirt = {
      url = "github:AshleyYakeley/NixVirt";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helix-plugins = {
      url = "git+https://codeberg.org/maxschipper/helix-plugins-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Not packaged by `helix-plugins`, its HM modules declares `options.programs.helix.plugins`, which clashes helix-plugins
    helix-fcitx-focus = {
      # Newer commits need `editor-input-context`, which only exists in mtul0729/helix `steelix-chinese` fork
      url = "github:mtul0729/helix-fcitx-focus/0fb5ecad923799d2ec4091cc1735202bce41b705";
      flake = false;
    };
    # Let settings merged with the packaged version's own default settings.toml,
    # so only the custom settings are need to specify
    omniwm-nix = {
      url = "github:mst-mkt/omniwm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-skills = {
      url = "git+ssh://forgejo@git.proteus.eu.org/proteus/agent-skills";
      flake = false;
    };
    marimo-skills = {
      url = "github:marimo-team/marimo-pair/v0.1.0";
      flake = false;
    };
    nixos-secrets = {
      url = "git+ssh://forgejo@git.proteus.eu.org/proteus/nixos-secrets";
      # url = "path:/home/proteus/Proteus/Projects/OSS/nixos-secrets";
      flake = false;
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs = {
        flake-parts.follows = "flake-parts";
        nixpkgs.follows = "nixpkgs";
      };
    };
    magpie = {
      url = "github:yetone/magpie-releases";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nur-packages = {
      url = "git+https://git.proteus.eu.org/proteus/nur-packages";
      # url = "path:/home/proteus/Proteus/Projects-Ref/nur-packages";
      inputs.meta-flake.follows = "meta-flake";
    };
  };
  outputs =
    inputs@{ meta-flake, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      debug = true;
      inherit (meta-flake.const) systems;
      imports = [
        ./checks.nix
        ./dev-shells.nix
        ./export-modules.nix
        ./main.nix
        ./module-args.nix
        meta-flake.flakeModules.pkgs
        meta-flake.flakeModules.treefmt
      ];
    };
}
