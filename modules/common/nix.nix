{
  lib,
  config,
  const,
  pkgs,
  ...
}:
{
  environment.systemPackages =
    lib.singleton pkgs.git # Required by flake
    # Toggle remote builders at runtime without a rebuild:
    ++ lib.optionals (config.nix.buildMachines != [ ]) [
      (pkgs.writeShellScriptBin "nix-remote-build-off" "sudo rm -f /etc/nix/machines")
      (pkgs.writeShellScriptBin "nix-remote-build-on" "sudo ln -sfn /etc/static/nix/machines /etc/nix/machines")
    ];
  nix = {
    # NOTE:
    # - Nix always prefer build remotely, the job is built locally only if no remote is free.
    #   Ref: https://github.com/NixOS/nix/issues/2589
    # - Each machine lists its builders in machines/<system>/<host>/remote-build.nix, using `mylib.mkBuildMachineCfg`
    #
    # Ref:
    # 1. https://nix.dev/manual/nix/2.36/advanced-topics/distributed-builds.html
    # 2. https://nixos.wiki/wiki/Distributed_build
    distributedBuilds = true; # Just a toggle for `nix.buildMachines`

    # set local's max-job to 0 to force remote building (disable local building)
    # settings.max-jobs = 0;

    # package = pkgs.nixVersions.latest; # Use latest nix, default is pkgs.nix
    gc = lib.mkMerge [
      {
        automatic = true;
        options = "--delete-older-than 7d";
      }
      (lib.optionalAttrs (!pkgs.stdenv.hostPlatform.isDarwin) { dates = "weekly"; })
    ];
    channel.enable = false; # Remove nix-channel related tools & configs, use flakes instead
    # Manual optimise storage: nix-store --optimise
    # https://nixos.org/manual/nix/stable/command-ref/conf-file.html#conf-auto-optimise-store
    optimise.automatic = true; # Add a timer to do optimise periodically
    extraOptions = ''
      warn-dirty = false
      http-connections = 12 # default 25
      builders-use-substitutes = true # Useful when the builder has a faster internet connection
    '';
    settings = lib.mkMerge [
      # Every x86 host I run has AVX2 (v3). Packages built with
      # `hostPlatform.gcc.arch = "x86-64-vN"` require `gccarch-x86-64-vN`
      (lib.mkIf pkgs.stdenv.hostPlatform.isx86_64 {
        system-features = [
          "gccarch-x86-64"
          "gccarch-x86-64-v2"
          "gccarch-x86-64-v3"
        ];
      })
      {
        auto-optimise-store = !pkgs.stdenv.hostPlatform.isDarwin; # Optimise the store after each build
        experimental-features = [
          "nix-command"
          "flakes"
        ]; # Enable flakes globally
        trusted-users = [ const.username ];
        # TIP: command line args on emergency: `--options substituers http://xxx`
        # Substituers here will be prefer than the official (https://cache.nixos.org)
        substituters = [ "https://nix-community.cachix.org" ];
        trusted-public-keys = [ "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=" ];
        sandbox =
          if pkgs.stdenv.hostPlatform.isDarwin then
            false
          # "relaxed" # KeePassXC
          else
            true;
        # The substituter will be appended to the default substituters when fetching packages.
        extra-substituters = [
          const.nixCache.url
          "https://cache.numtide.com"
          "https://hyprland.cachix.org"
          "https://noctalia.cachix.org"
          "https://cache.lantian.pub/lantian"
        ];
        extra-trusted-public-keys = [
          const.nixCache.publicKey
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
          "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
          "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
          "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
        ];
      }
      (lib.mkIf (config.time.timeZone == "Asia/Hong_Kong") {
        # NOTE: Nix sorts substituters by the Priority each cache advertises in its `nix-cache-info`
        substituters = lib.mkBefore [
          "https://mirror.sjtu.edu.cn/nix-channels/store" # status: https://mirror.sjtu.edu.cn/
          "https://mirrors.ustc.edu.cn/nix-channels/store" # status: https://mirrors.ustc.edu.cn/status/
          # "https://mirror.nyist.edu.cn/nix-channels/store" # 429
          # "https://mirrors.sustech.edu.cn/nix-channels/store"
          "https://mirror.nju.edu.cn/nix-channels/store"
          # "https://mirrors.ha.edu.cn/nix-channels/store" # 429
          "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
        ];
      })
    ];
  };
}
