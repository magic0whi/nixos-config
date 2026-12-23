{ const, ... }:
{
  # Remote builder endpoint for machines that shouldn't hold a personal SSH key
  # (see `modules/nixos_headless/remote-build.nix`). They log in as `nix-ssh` with
  # their own host key; sshd forces `nix-daemon --stdio`, so the key can't get a shell.
  nix.sshServe = {
    enable = true;
    protocol = "ssh-ng";
    write = true;
    # Clients upload their unsigned build inputs, which only trusted users may import.
    # NOTE: trusted-user is close to root on this machine's Nix store; only list hosts
    # you trust
    trusted = true;
    keys = map (host: const.networking.knownHosts.${host}) [
      "Proteus-NUC"
      "Proteus-VF2"
    ];
  };
}
