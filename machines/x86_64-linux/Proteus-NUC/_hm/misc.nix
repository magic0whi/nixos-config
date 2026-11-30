{ osConfig, ... }:
{
  programs.mpv.profiles.common.vulkan-device =
    if osConfig.hardware.nvidia.sync then "NVIDIA GeForce RTX 3070 Laptop GPU" else "Intel(R) UHD Graphics (TGL GT1)";

  # Noctalia ignores empty password submits by default. Allow them so pressing
  # Enter at the lock screen reaches PAM and Howdy can start a face scan
  programs.noctalia.settings.lockscreen.allow_empty_password = true;
}
