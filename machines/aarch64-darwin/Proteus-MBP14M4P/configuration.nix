{
  config,
  const,
  lib,
  ...
}:
{
  vars.hostAddrs.${config.networking.hostName}.easytier = {
    ipv4 = "10.0.0.4/24";
    ipv6 = "fdfe:dcba:9877::4/64";
    subdomains = {
      A = [ "llama" ];
      AAAA = [ "llama" ];
    };
  };

  services.sing-box.generateMobileConfig.enable = true;
  ## BEGIN nix.nix
  # nix-darwin leaves `system-features` unset (the daemon auto-detects them), but builders' features are advertised
  # to clients (`mylib.mkBuildMachineCfg`), so pin what `nix config show system-features` reports here
  nix.settings.system-features = [
    "apple-virt"
    "benchmark"
    "big-parallel"
    "nixos-test"
  ];
  ## END nix.nix
  ## BEGIN easytier.nix
  services.easytier.instances.main.settings.peers =
    lib.singleton "udp://${const.networking.allHostAddrs.Proteus-Desktop.wire.ipv4NoCidr}";
  ## END easytier.nix
  ## BEGIN traefik.nix
  services.traefik.dynamicConfigOptions.http = {
    routers.llama-server = {
      rule = "Host(`llama.${const.domain}`)";
      entryPoints = [ "websecure" ];
      service = "llama-server";
      tls = { };
    };
    services.llama-server.loadBalancer = {
      servers = [ { url = "http://127.0.0.1:8080"; } ];
      responseForwarding.flushInterval = "-1"; # flush SSE token chunks immediately
    };
  };
  ## END traefik.nix
}
