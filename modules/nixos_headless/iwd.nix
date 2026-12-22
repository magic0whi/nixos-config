{
  networking.wireless.iwd.enable = true;
  networking.wireless.iwd.settings = {
    General.Country = "US";
    # Keep the kernel's interface (and its predictable udev name) instead of letting iwd
    # destroy it and recreate `wlan0`.
    # Ref: iwd.config(5)
    # WARN: the `--nointerfaces 'wlan[0-9]'` has same effect but also skips
    # adapters that appear after iwd starts (USB hotplug, or the VF2's ECR6600U
    # after its ~20s firmware download) while they are still
    # `wlanN`, and iwd never checks them again after the rename
    DriverQuirks.DefaultInterface = "*";
  };
  # Either
  systemd.network.links."80-iwd".enable = false;
  # Or
  # environment.etc."systemd/network/80-iwd.link".source = lib.mkForce (mylib.mkOutOfStoreSymlink "/dev/null");
}
