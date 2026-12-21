{ const, pkgs, ... }:
{
  services = {
    printing.enable = true; # Enable CUPS to print documents.
    geoclue2.enable = true; # Enable geolocation services.
    udev.packages = with pkgs; [
      platformio # udev rules for platformio
      openocd # Required by paltformio, ref: https://github.com/NixOS/nixpkgs/issues/224895
      openfpgaloader
    ];
    # A key remapping daemon for Linux, ref: https://github.com/rvaiya/keyd
    keyd = {
      enable = true;
      keyboards.default.settings = {
        main = {
          # Overloads the CapsLock key to function as both escape (when tapped) and control (when held)
          capslock = "overload(control, esc)";
          # I use F19 to mimic macOS: tap to toggle 中/英, hold for capslock
          # F19 is a key in F13-F24 that XKB leaves as unmapped. Ctrl is needed for Rime: its ascii_composer rejects
          # plain keys in ascii mode before key_binder sees them, but passes modified keys through
          # `timeout()` ref: https://github.com/rvaiya/keyd/blob/f564288ac2b19d2305a5b39023c474805ff8fce5/docs/keyd.scdoc#L754
          esc = "timeout(C-f19, 300, capslock)";
        };
      };
    };
  };
  # To test:
  # `udevadm info --query=path --name=/dev/sda`
  # `sudo udevadm test -a add $(ls -d /sys/block/sda/device/scsi_disk/*)`
  # `sudo udevadm test -a add /devices/pci0000:00/0000:00:14.0/usb4/4-1/4-1:1.0/host0/target0:0:0/0:0:0:0/block/sda`
  services.udev.extraRules = ''
    # USB SSD Trim
    ACTION=="change", SUBSYSTEM=="scsi_disk", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="a583", ATTR{provisioning_mode}="unmap"
    ACTION=="add", SUBSYSTEM=="block", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="a583", RUN+="${pkgs.systemd}/bin/udevadm trigger --action=change --subsystem-match=scsi_disk"
  '';

  hardware.sane.enable = true;
  environment.systemPackages = with pkgs; [ simple-scan ];
  # Needed for SSH/headless use; a locally logged-in desktop user gets
  # access automatically through udev uaccess rules.
  users.users.${const.username}.extraGroups = [ "scanner" ];
}
