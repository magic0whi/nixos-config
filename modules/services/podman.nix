{ const, ... }:
{
  users.users.${const.username}.extraGroups = [ "podman" ];

  virtualisation = {
    oci-containers.backend = "podman";
    containers.registries.settings.unqualified-search-registries = [ "docker.io" ];
    podman = {
      enable = true;
      # Enable aardvark-dns on the default podman0 bridge so containers can resolve
      # each other and forward upstream queries through host systemd-resolved (split DNS).
      defaultNetwork.settings.dns_enabled = true;
      autoPrune.enable = true;
    };
  };
}
