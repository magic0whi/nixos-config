# NOTE:
# - impermanence will mounts the dirs/files list below to /persistent. If the directory/file already exists in the root
#   filesystem, you should move those files/directories to /persistent first!
# - Impermance can not coexist with `config.system.build.images.iso`, don't import this file if you wanna generate
#   bootable iso
# - Impermance is not compatible with `system.etc.overlay.enable`
#
# TIP: to show impermanence usage, run `sudo ncdu -x /`
#
# There are two ways to clear the root filesystem on every boot:
# - Use tmpfs for /
# - (btrfs/zfs only) take a blank snapshot of the root filesystem and revert to it on every boot via:
#   boot.initrd.postDeviceCommands = ''
#     mkdir -p /run/mymount
#     mount -o subvol=/ /dev/disk/by-uuid/UUID /run/mymount
#     btrfs subvolume delete /run/mymount
#     btrfs subvolume snapshot / /run/mymount
#   '';
#   See also https://grahamc.com/blog/erase-your-darlings/
{
  config,
  lib,
  ...
}:
let
  hm_enabled = config ? home-manager;
in
{
  fileSystems = lib.mkMerge [
    { "/persistent".neededForBoot = true; }
    (lib.mkIf hm_enabled { "/home".neededForBoot = true; })
  ];

  environment.persistence."/persistent" = {
    # Sets the mount option x-gvfs-hide on all the bind mounts to hide them from the file manager
    hideMounts = true;
    # GLib treats bind mounts of a subdirectory as system internal and refuses
    # to trash on them unless they carry x-gvfs-trash.
    # x-gvfs-trash: GIO trashes into `~/.local/share/Trash` only files on the
    # same filesystem as `$HOME`; any other file goes to `.Trash-$UID` at the
    # top of its own mount.
    #
    # WARN: Don't persist `~/.local/share/Trash`: as a bind mount it would live
    # on /persistent while `$HOME` stays on the ephemeral filesystem, so trashing
    # an ephemeral file would move across filesystems and fail with EXDEV ("Unable
    # to trash file ...across filesystem boundaries").
    allowTrash = true;
    directories = [
      "/etc/ssh"
      "/etc/nix/inputs"

      "/var/log"
      "/var/lib"
    ];
    files = [ "/etc/machine-id" ];

    # The following directories will be passed to /persistent/home/$USER
    users = lib.mkIf hm_enabled (
      lib.mapAttrs (_: _: {
        directories = [
          ".pki" # NSS-based programs. Chrome keeps user-imported CA certs here

          # TODO: Try emacs
          # doom-emacs
          # ".config/emacs"
        ];
        # files = [".wakatime.cfg"];
      }) config.home-manager.users
    );
  };
}
