lib: {
  # btrfs root shared by cloud providers and SBCs; wrap it per host (e.g. LUKS on GCP, bare partition on OCI and VF2)
  mkBtrfsLayout =
    {
      config,
      swapSize ? "2G",
    }:
    let
      garage = config.services.garage;
    in
    lib.mkMerge [
      {
        type = "btrfs";
        # extraArgs = [ "-f" ]; # Override existing partition
        # Subvolumes must set a mountpoint in order to be mounted, unless their parent is mounted
        subvolumes =
          let
            mountOptions = [
              "discard=async"
              "compress=zstd"
              "noatime"
            ];
          in
          {
            # NOTE: @ is a convention for subvolume, make it discerning from direcroties
            "@root" = {
              mountpoint = "/";
              inherit mountOptions;
            };
            # Home Manager requires the /home mountpoint to be exist
            "@home" = {
              mountpoint = "/home";
              inherit mountOptions;
            };
            "@nix" = {
              mountpoint = "/nix";
              inherit mountOptions;
            };
            "@persistent" = {
              mountpoint = "/persistent";
              inherit mountOptions;
            };
            "@swap" = {
              mountpoint = "/.swapvol";
              # NOTE: You can't set per-subvolume nodatacow, nodatasum, or compress using mount options
              # https://btrfs.readthedocs.io/en/latest/Administration.html
              mountOptions = [
                "discard=async"
                "noatime"
              ];
              swap.swapfile.size = swapSize;
            };
          };
        # mountpoint = "/btrfs-root";
        # swap = { # swapfiles under `/btrfs-root`
        #   swapfile.size = "20M";
        #   swapfile1.size = "20M";
        # };
      }
      (lib.mkIf garage.enable {
        # NOTE: btrfs compression is fs-wide (see the @swap note) so it's
        # disabled for this subvolume via the `compression` property instead
        subvolumes."@garage" = {
          mountpoint = dirOf garage.settings.data_dir;
          mountOptions = [
            "discard=async"
            "noatime"
          ];
        };
        # `btrfs subvolume create` can't set the compression property
        postCreateHook = ''
          MOUNT_POINT=$(mktemp -d)
          mount "$device" "$MOUNT_POINT" -o subvol=@garage
          btrfs property set "$MOUNT_POINT" compression none
          umount "$MOUNT_POINT"
          rmdir "$MOUNT_POINT"
        '';
      })
    ];
}
