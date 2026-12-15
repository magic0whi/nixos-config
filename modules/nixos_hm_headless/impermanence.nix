{
  # `home.persistence` has its own defaults, separate from the system's `environment.persistence`
  home.persistence."/persistent" = {
    hideMounts = true; # x-gvfs-hide: keep each bind mount out of file managers' device list
    allowTrash = true; # x-gvfs-trash, see modules/nixos_headless/impermanence.nix
  };
}
