{ config, const, ... }:
{
  # Remote builder endpoint, the nix-darwin stand-in for NixOS's `nix.sshServe` (see
  # `modules/services/nix-ssh-serve.nix`). Clients log in as `${const.username}` (already a trusted-user) with
  # their own host key; `restrict` + the forced command mean that key can only talk to the Nix daemon
  users.users.${const.username}.openssh.authorizedKeys.keys = map (
    host: ''restrict,command="${config.nix.package}/bin/nix-daemon --stdio" ${const.networking.knownHosts.${host}}''
  ) [ "Proteus-NUC" ];
}
