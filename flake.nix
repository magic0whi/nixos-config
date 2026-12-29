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
    nixpkgs-mainline.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Pinned as of 2026-11-29, branch: master
    home-manager = {
      url = "git+https://git.proteus.eu.org/proteus/home-manager";
      # The `follows` keyword in inputs is used for inheritance.
      # Here, `inputs.nixpkgs` of home-manager is kept consistent with the
      # `inputs.nixpkgs` of the current flake, to avoid problems caused by
      # different versions of nixpkgs dependencies.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    lanzaboote = {
      url = "github:nix-community/lanzaboote/69c7f74b872aae4f360bdd0050106e0fddfed7aa";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-12
    impermanence = {
      url = "github:nix-community/impermanence/fa627f4c8b8e92f58f58a73d99ee4e1304e64eb2";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
    # Pinned as of 2026-11-29
    nixpak = {
      url = "github:nixpak/nixpak/de35dcd3478c078d6a679031f002b18c7d2d532f";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    sops-nix = {
      url = "github:Mic92/sops-nix/d5abe5e53200ad48254e8e6bd95e6cef94e66577";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-12
    deploy-rs = {
      url = "github:serokell/deploy-rs/1cec0527bd09074bbee6d4461900ce5d58267217";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-12
    nix-darwin = {
      url = "git+https://git.proteus.eu.org/proteus/nix-darwin/?ref=main";
      # url = "path:/Users/proteus/Proteus/Projects-Ref/nosync/nix-darwin";
      # url = "path:/home/proteus/Works-References/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    catppuccin = {
      url = "github:catppuccin/nix/52d3e4d6acd366265fdb19e64c660b40c5ba4ee4";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    disko = {
      url = "github:nix-community/disko/44761d4f745b95e037458a0e57133c5700c8e320";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/ea392e95934155edf72f1caece1d6ba4d05cbcbb";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    i915-sriov-dkms = {
      url = "github:strongtz/i915-sriov-dkms/28cdefc17ddce610fe608d8ba224016ed6315d27";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # `release` only advances once Hydra has built and cached the kernels. Don't override its nixpkgs: the CachyOS
    # patches are matched to it, and `overlays.pinned` relies on it for binary cache hits
    nix-cachyos-kernel = {
      url = "github:xddxdd/nix-cachyos-kernel/release";
      inputs.flake-parts.follows = "flake-parts";
    };
    # Pinned as of 2026-11-29
    niks3 = {
      url = "github:Mic92/niks3/v1.19.0";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "meta-flake/treefmt-nix";
      };
    };
    # Pinned as of 2026-11-12
    lix-module.follows = "meta-flake/lix-module";
    # Pinned as of 2026-11-29
    noctalia = {
      url = "github:noctalia-dev/noctalia/v5.6.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter/v1.7.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dns-nix = {
      url = "git+https://git.proteus.eu.org/proteus/dns.nix";
      # url = "path:/home/proteus/Proteus/Projects-Ref/nosync/dns.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    NixVirt = {
      url = "github:AshleyYakeley/NixVirt/b9489f0e4b1cef1d5fe5dcc48f705c1cdfc9e7a8";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Steel (Scheme) plugin-enabled fork
    helix = {
      url = "github:mattwparas/helix/steel-event-system";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helix-plugins = {
      url = "git+https://codeberg.org/maxschipper/helix-plugins-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Not packaged by `helix-plugins`
    helix-fcitx-focus = {
      # Newer commits need `editor-input-context`, which only exists in mtul0729/helix `steelix-chinese` fork
      url = "github:mtul0729/helix-fcitx-focus/0fb5ecad923799d2ec4091cc1735202bce41b705";
      flake = false;
    };
    # Pinned as of 2026-11-25
    # Let settings merged with the packaged version's own default settings.toml,
    # so only the custom settings are need to specify
    omniwm-nix = {
      url = "github:mst-mkt/omniwm.nix/80e609061cc09d6df1724dacafe606f0070c4ee2";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-skills = {
      url = "git+ssh://forgejo@git.proteus.eu.org/proteus/agent-skills";
      flake = false;
    };
    marimo-skills = {
      url = "github:marimo-team/marimo-pair";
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
