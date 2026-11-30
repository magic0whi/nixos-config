{
  description = "Proteus' nix configuration for NixOS & nix-darwin";
  inputs = {
    # Pinned as of 2026-11-30, branch: nixos-unstable
    nixpkgs.url = "github:magic0whi/nixpkgs/nixos-unstable";
    # nixpkgs.url = "git+https://git.proteus.eu.org/proteus/nixpkgs/?ref=nixos-unstable";
    # nixpkgs.url = "path:/Users/proteus/Proteus/Projects-Ref/nosync/nixpkgs";
    # Take sing-box from a newer nixpkgs
    # nixpkgs-sing-box.url = "github:NixOS/nixpkgs/f9a75f41be3a74eab55d3a7679d34ad6cc0da977";
    # Pinned as of 2026-11-29, branch: master
    home-manager = {
      url = "github:nix-community/home-manager/5f5abf5eb8de62d954232f3797b5bf4505656b91";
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
      url = "github:strongtz/i915-sriov-dkms/2026.11.26";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    treefmt-nix = {
      url = "github:numtide/treefmt-nix/36bb2486e0426bb2b4bee60f62378aa45f8a74e2";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-29
    niks3 = {
      url = "github:Mic92/niks3/v1.19.0";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "treefmt-nix";
      };
    };
    # Pinned as of 2026-11-12
    flake-parts.url = "github:hercules-ci/flake-parts/ea2630b7470978622c7689a1ff75d2b389175399";
    # Pinned as of 2026-11-29, branch release-2.96
    lix = {
      url = "https://git.lix.systems/lix-project/lix/archive/202b739704a2d3a8e7dfb4cdd53435adbac3d889.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-12
    lix-module = {
      url = "https://git.lix.systems/lix-project/nixos-module/archive/9311ca94aac0ff3378ab4eea887284d11de94158.tar.gz";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        lix.follows = "lix";
      };
    };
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
    # Pinned as of 2026-11-29
    nixvim = {
      url = "github:nix-community/nixvim/b67578f451bd779e79ec42f8153a403421a4b266";
      # inputs.nixpkgs.follows = "nixpkgs"; # nixvim recommend against using follows
    };
    # Pinned as of 2026-11-29
    helix = {
      url = "github:helix-editor/helix/1a3fdfda6dfdda4567af6093a6249bb2bb422fc6";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned as of 2026-11-25
    # Let settings merged with the packaged version's own default settings.toml,
    # so only the custom settings are need to specify
    omniwm-nix = {
      url = "github:mst-mkt/omniwm.nix/80e609061cc09d6df1724dacafe606f0070c4ee2";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dev-flake = {
      url = "git+https://git.proteus.eu.org/proteus/dev-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        treefmt-nix.follows = "treefmt-nix";
        flake-parts.follows = "flake-parts";
      };
    };
    agent-skills = {
      url = "git+ssh://forgejo@git.proteus.eu.org/proteus/agent-skills";
      flake = false;
    };
    mySecrets = {
      url = "git+ssh://forgejo@git.proteus.eu.org/proteus/nixos-secrets";
      # url = "path:/home/proteus/Proteus/Projects/OSS/nixos-secrets";
      flake = false;
    };
  };
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      debug = true;
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "riscv64-linux"
      ];
      imports = [
        ./checks.nix
        ./dev-shells.nix
        ./export-modules.nix
        ./main.nix
        ./module-args.nix
        ./treefmt.nix
      ];
    };
}
