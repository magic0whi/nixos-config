{ config, const, ... }:
{
  disko.devices.disk.main.content.partitions.root = {
    type = "CA7D7CCB-63ED-4C53-861C-1742536059CC"; # Linux LUKS
    size = "100%";
    content = {
      type = "luks";
      name = "crypted-root";
      extraFormatArgs = [ "--pbkdf-memory=${toString (64 * 1024)}" ];
      # passwordFile = builtins.toFile "secret.key" "vmtest"; # NOTE comment-out on deploy
      settings = {
        # keyFile = "/etc/dm_keyfile.key";
        # keyFileTimeout = 15;
        allowDiscards = true;
        bypassWorkqueues = true;
        # fallbackToPassword = false;
      };
      content = const.disko.mkBtrfsLayout { inherit config; };
    };
  };
}
