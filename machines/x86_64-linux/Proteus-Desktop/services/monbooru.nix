# Monbooru (tag-based media gallery) + Monloader (gallery-dl downloader & reverse lookup)
#
# Ref: https://github.com/monbooru/monbooru/blob/main/docker/docker-compose.yml
# Ref: https://monbooru.github.io/mondocs/advanced/configuration.html
#
# NOTE: Uses the `-lite` image (no bundled ONNX worker); GPU auto-tagging is offloaded to
# `monworker` on Proteus-NUC over the private Easytier mesh.
{
  config,
  const,
  ...
}:
let
  hostname = config.networking.hostName;
  monbooru_port = toString 8455;
  monloader_port = toString 8456;
  mount_path = "${const.storagePath}/monbooru";

  containers = config.virtualisation.oci-containers.containers;
  network = "monbooru";
  user = "${toString config.users.users.${const.username}.uid}:${toString config.users.groups.storage.gid}";
in
{
  vars =
    let
      subs = [
        "monbooru"
        "monloader"
      ];
    in
    {
      hostAddrs.${hostname}.easytier.subdomains = {
        A = subs;
        AAAA = subs;
      };
      forwardAuthServices = subs;
    };

  systemd.tmpfiles.settings."10-monbooru-dirs" =
    let
      dir = {
        user = const.username;
        group = "storage";
        mode = "0775";
      };
    in
    {
      ${mount_path}.d = dir;
      "${mount_path}/config".d = dir;
      "${mount_path}/data".d = dir;
      "${mount_path}/gallery".d = dir;
      "${mount_path}/monloader".d = dir;
      "${mount_path}/monloader/config".d = dir;
    };

  virtualisation.oci-containers.containers = {
    monbooru = {
      # latest-lite (v1.25.0)
      image = "ghcr.io/monbooru/monbooru@sha256:ccbeec54a63e45dc7b43bb5633edd254e42895a58e98ab4539063dccbf5b6a2f";
      inherit user;
      ports = [
        "127.0.0.1:${monbooru_port}:8455"
        # Expose directly on the private Easytier IPv4 so remote monworker can pair
        # without hitting Authelia ForwardAuth and so monbooru sees the worker's real IP.
        "${config.vars.hostAddrs.${hostname}.easytier.ipv4NoCidr}:${monbooru_port}:8455"
      ];
      environment = {
        TZ = config.time.timeZone;
        MONBOORU_SERVER_BIND_ADDRESS = "0.0.0.0:8455";
        MONBOORU_SERVER_BASE_URL = "https://monbooru.${const.domain}";
        MONBOORU_SERVER_MONLOADER_URL = "https://monloader.${const.domain}";
        MONBOORU_MONLOADER_API_URL = "http://monloader:8456";
        MONBOORU_TAGGER_LOCAL_WORKER = "false";
      };
      volumes = [
        "${mount_path}/config:/config"
        "${mount_path}/data:/data"
        "${mount_path}/gallery:/gallery"
        "${config.security.pki.caBundle}:/etc/ssl/certs/ca-certificates.crt:ro"
      ];
      extraOptions = [
        "--network=${network}"
        "--security-opt=no-new-privileges:true"
        "--cap-drop=ALL"
        "--cap-add=CHOWN"
        "--cap-add=DAC_OVERRIDE"
      ];
    };

    monloader = {
      # latest
      image = "ghcr.io/monbooru/monloader@sha256:ba2abcc2c0a19888a51d84768bda7a2b39d59a7e554d78533c552d84bdef6df4";
      inherit user;
      ports = [ "127.0.0.1:${monloader_port}:8456" ];
      dependsOn = [ "monbooru" ];
      environment = {
        TZ = config.time.timeZone;
        MONLOADER_SERVER_BIND_ADDRESS = "0.0.0.0:8456";
        MONLOADER_SERVER_BASE_URL = "https://monloader.${const.domain}";
        MONLOADER_MONBOORU_API_URL = "http://monbooru:8455";
        MONLOADER_MONBOORU_WEB_URL = "https://monbooru.${const.domain}";
      };
      volumes = [
        "${mount_path}/monloader/config:/config"
        "${config.security.pki.caBundle}:/etc/ssl/certs/ca-certificates.crt:ro"
      ];
      extraOptions = [
        "--network=${network}"
        "--security-opt=no-new-privileges:true"
        "--cap-drop=ALL"
      ];
    };
  };

  systemd.services = {
    "docker-network-${network}" = {
      path = [ config.virtualisation.docker.package ];
      wantedBy = [ "multi-user.target" ];
      after = [
        "docker.service"
        "docker.socket"
      ];
      script = "docker network inspect ${network} >/dev/null 2>&1 || docker network create ${network}";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = "yes";
        ExecStop = "${config.virtualisation.docker.package}/bin/docker network rm ${network}";
      };
    };

    ${containers.monbooru.serviceName} = {
      after = [
        "docker-network-${network}.service"
        "easytier-online.service"
      ];
      requires = [ "docker-network-${network}.service" ];
      wants = [ "easytier-online.service" ];
      unitConfig.RequiresMountsFor = [ mount_path ];
    };

    ${containers.monloader.serviceName} = {
      after = [ "docker-network-${network}.service" ];
      requires = [ "docker-network-${network}.service" ];
      unitConfig.RequiresMountsFor = [ mount_path ];
    };
  };

  services.traefik.dynamicConfigOptions.http = {
    routers = {
      monbooru = {
        rule = "Host(`monbooru.${const.domain}`)";
        entryPoints = [ "websecure" ];
        middlewares = [ "authelia-auth" ];
        service = "monbooru";
        tls = { };
      };
      monloader = {
        rule = "Host(`monloader.${const.domain}`)";
        entryPoints = [ "websecure" ];
        middlewares = [ "authelia-auth" ];
        service = "monloader";
        tls = { };
      };
    };
    services = {
      monbooru.loadBalancer.servers = [ { url = "http://127.0.0.1:${monbooru_port}"; } ];
      monloader.loadBalancer.servers = [ { url = "http://127.0.0.1:${monloader_port}"; } ];
    };
  };
}
