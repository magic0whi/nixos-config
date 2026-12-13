{
  mySecrets,
  config,
  const,
  lib,
  ...
}:
{
  services.trafficQuota.enable = lib.mkDefault true;
  # To test, run `nix run .#nixosConfigurations.<name>.config.system.build.vmWithDisk`
  # Configurations only apply to vmWithDisko
  virtualisation.vmVariantWithDisko = {
    # https://github.com/nix-community/disko/issues/1157#issuecomment-3559146597
    users.users.${const.username}.initialHashedPassword = const.hashes.initial_hashed_password;
    virtualisation.fileSystems = {
      "/home".neededForBoot = true;
      "/persistent".neededForBoot = lib.mkForce true;
    };
  };
  # services.cloud-init = {
  #   enable = true;
  #   network.enable = true; # Let cloud-init manage networking/DNS
  #   settings = {
  #     preserve_hostname = true; # Let NixOS manage hostname
  #     manage_etc_hosts = false; # Let NixOS manage /etc/hosts
  #     datasource_list = ["GCE"];
  #   };
  # };
  # networking.useDHCP = false; # cloud-init
  ## BEGIN ddclient.nix
  sops.secrets =
    let
      sharedCfg = {
        sopsFile = mySecrets.Cloud."ddclient.sops.yaml";
        restartUnits = [ "ddclient.service" ];
      };
    in
    {
      ddclient_namecheap_password = sharedCfg;
      ddclient_cloudflare_password = sharedCfg;
    };
  services.ddclient = {
    enable = true;
    # Ref: https://ddclient.net/protocols.html
    # protocol = "namecheap";
    # server = "dynamicdns.park-your-domain.com";
    # username = const.cloudDomain;
    # domains = [ config.networking.hostName ];
    # passwordFile = config.sops.secrets.ddclient_namecheap_password.path;
    usev6 = ""; # disable IPv6 since Namecheap DDNS does not support AAAA records

    # Cloudflare setup
    protocol = "cloudflare";
    zone = const.cloudDomain;
    username = "token";
    # Profile -> API Tokens -> Create Token -> API token templates (Edit zone DNS)
    passwordFile = config.sops.secrets.ddclient_cloudflare_password.path;
    domains = [ "${lib.toLower config.networking.hostName}.${const.cloudDomain}" ]; # NOTE: Requires FQDN
  };
  ## END ddclient.nix
}
