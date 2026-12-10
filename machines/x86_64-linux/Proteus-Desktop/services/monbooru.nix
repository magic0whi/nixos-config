# Ref: https://monbooru.github.io/mondocs/advanced/configuration.html
{
  config,
  const,
  lib,
  ...
}:
let
  monbooru_port = toString 8455;
  monloader_port = toString 8456;
  mount_path = "${const.storagePath}/monbooru";

  network = "monbooru";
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
      hostAddrs.${config.networking.hostName}.easytier.subdomains = {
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

  # Ref: https://github.com/monbooru/monbooru/blob/v1.25.1/docker/docker-compose.yml
  virtualisation.oci-containers.containers =
    let
      monbooru_pub_url = "https://monbooru.${const.domain}";
      monloader_pub_url = "https://monloader.${const.domain}";

      user = "${toString config.users.users.${const.username}.uid}:${toString config.users.groups.storage.gid}";
    in
    {
      monbooru = {
        # v1.25.1-lite, the `-lite` image has no bundled ONNX worker; GPU
        # auto-tagging is offloaded to `monworker`.
        image = "ghcr.io/monbooru/monbooru@sha256:fa22adc9411f4defa31b039b7e19899faa98e081cb2794b90adf461fe3a166d2";
        inherit user;
        ports = [ "127.0.0.1:${monbooru_port}:8455" ];
        environment = {
          MONBOORU_SERVER_BIND_ADDRESS = "0.0.0.0:8455";
          MONBOORU_SERVER_BASE_URL = monbooru_pub_url;
          MONBOORU_SERVER_MONLOADER_URL = monloader_pub_url;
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
        # v1.15.1, online media downloader for monbooru.
        image = "ghcr.io/monbooru/monloader@sha256:ba2abcc2c0a19888a51d84768bda7a2b39d59a7e554d78533c552d84bdef6df4";
        inherit user;
        ports = [ "127.0.0.1:${monloader_port}:8456" ];
        dependsOn = [ "monbooru" ];
        environment = {
          MONLOADER_SERVER_BIND_ADDRESS = "0.0.0.0:8456";
          MONLOADER_SERVER_BASE_URL = monloader_pub_url;

          MONLOADER_MONBOORU_API_URL = "http://monbooru:8455";
          MONLOADER_MONBOORU_WEB_URL = monbooru_pub_url;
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

  systemd.services =
    let
      containers = config.virtualisation.oci-containers.containers;
      share_cfg = {
        after = [ "docker-network-${network}.service" ];
        requires = [ "docker-network-${network}.service" ];
        unitConfig.RequiresMountsFor = [ mount_path ];
      };
    in
    {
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

      ${containers.monbooru.serviceName} = lib.mkMerge [
        share_cfg
        {
          after = [ "easytier-online.service" ];
          wants = [ "easytier-online.service" ];
        }
      ];

      ${containers.monloader.serviceName} = share_cfg;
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
