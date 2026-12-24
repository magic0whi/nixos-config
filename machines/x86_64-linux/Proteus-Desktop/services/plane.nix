{
  mySecrets,
  const,
  config,
  mylib,
  lib,
  ...
}:
let
  app_release = "stable";
  mount_path = const.storagePath;
  path_prefix = "${mount_path}/plane";

  backend_volumes = [
    "${./plane_gitea_authelia.py}:/code/plane/authentication/provider/oauth/gitea.py"
    "${config.security.pki.caBundle}:/etc/ssl/certs/ca-certificates.crt:ro"
  ];

  pgdata = "/var/lib/postgresql/data";

  restart_units = with config.virtualisation.oci-containers.containers; {
    plane-web = "${plane-web.serviceName}.service";
    plane-space = "${plane-space.serviceName}.service";
    plane-admin = "${plane-admin.serviceName}.service";
    plane-live = "${plane-live.serviceName}.service";
    plane-api = "${plane-api.serviceName}.service";
    plane-worker = "${plane-worker.serviceName}.service";
    plane-beat-worker = "${plane-beat-worker.serviceName}.service";
    plane-migrator = "${plane-migrator.serviceName}.service";
    plane-db = "${plane-db.serviceName}.service";
    plane-redis = "${plane-redis.serviceName}.service";
    plane-mq = "${plane-mq.serviceName}.service";
    plane-proxy = "${plane-proxy.serviceName}.service";
  };

  hostname = config.networking.hostName;
in
{
  vars.hostAddrs.${hostname}.easytier.subdomains =
    let
      subs = [ "plane" ];
    in
    {
      A = subs;
      AAAA = subs;
    };

  sops =
    let
      sopsFile = mySecrets.${hostname}."plane.sops.yaml";

      backend_units = with restart_units; [
        plane-api
        plane-worker
        plane-beat-worker
        plane-migrator
      ];
    in
    {
      secrets = {
        plane_s3_access_key = {
          inherit sopsFile;
          restartUnits = backend_units;
        };
        plane_s3_secret_key = {
          inherit sopsFile;
          restartUnits = backend_units;
        };
        plane_gitea_client_secret = {
          inherit sopsFile;
          restartUnits = backend_units;
        };
        plane-live_app_secret = {
          inherit sopsFile;
          restartUnits = [ restart_units.plane-live ] ++ backend_units;
        };
        plane_postgres_password = {
          inherit sopsFile;
          restartUnits = [ restart_units.plane-db ] ++ backend_units;
        };
        plane_rabbitmq_password = {
          inherit sopsFile;
          restartUnits = [ restart_units.plane-mq ] ++ backend_units;
        };
        plane_app_secret = {
          inherit sopsFile;
          restartUnits = backend_units;
        };
      };
      templates =
        let
          AWS_S3_BUCKET_NAME = "plane";
        in
        {
          "plane_app.env" = {
            restartUnits = backend_units;
            content = mylib.toEnv {
              # For default values, Ref:
              # https://github.com/makeplane/plane/blob/1e8f3630c7697129b61eb57f2453f0bf09224920/apps/api/plane/settings/common.py
              WEB_URL = "https://plane.${const.domain}";
              CORS_ALLOWED_ORIGINS = "https://plane.${const.domain}";
              REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
              # DEBUG = 1;
              GUNICORN_WORKERS = 5;

              # DB & Auth Secrets
              # Secret Key (Primary cryptographic key for the main backend application)
              SECRET_KEY = config.sops.placeholder.plane_app_secret;
              DATABASE_URL = "postgresql://plane:${config.sops.placeholder.plane_postgres_password}@plane-db/plane";
              AMQP_URL = "amqp://plane:${config.sops.placeholder.plane_rabbitmq_password}@plane-mq:5672/plane";

              # Live server environment variables (Shared auth key for real-time WebSocket architecture)
              LIVE_SERVER_SECRET_KEY = config.sops.placeholder.plane-live_app_secret;

              # Authelia SSO
              IS_GITEA_ENABLED = 1;
              GITEA_HOST = "https://auth.${const.domain}";
              GITEA_CLIENT_ID = "plane";
              GITEA_CLIENT_SECRET = config.sops.placeholder.plane_gitea_client_secret;
              ENABLE_GITEA_SYNC = 1;

              # S3 on the host's Garage. Not `USE_MINIO`: that signs URLs for WEB_URL/<bucket> and relies on
              # plane-proxy's hard-coded `plane-minio:9000` upstream, but Garage only listens on the host's
              # loopback. Browsers and the backend both use Garage's Traefik endpoint instead, so the bucket
              # needs a CORS rule for WEB_URL (presigned POST uploads)
              inherit AWS_S3_BUCKET_NAME;
              AWS_ACCESS_KEY_ID = config.sops.placeholder.plane_s3_access_key;
              AWS_SECRET_ACCESS_KEY = config.sops.placeholder.plane_s3_secret_key;
              AWS_S3_ENDPOINT_URL = "https://${hostname}.s3.${const.domain}";
              AWS_REGION = config.services.garage.settings.s3_api.s3_region;
              AWS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt"; # botocore ignores REQUESTS_CA_BUNDLE
            };
          };
          "plane-proxy.env" = {
            restartUnits = [ restart_units.plane-proxy ] ++ backend_units;
            content = mylib.toEnv {
              APP_DOMAIN = "plane.${const.domain}";
              FILE_SIZE_LIMIT = 5242880;
              BUCKET_NAME = AWS_S3_BUCKET_NAME;
              SITE_ADDRESS = ":80";
            };
          };
          "plane-db.env" = {
            restartUnits = [ restart_units.plane-db ] ++ backend_units;
            content = mylib.toEnv {
              POSTGRES_USER = "plane";
              # NOTE: Changing POSTGRES_PASSWORD here or in secrets.env after the database
              # is already initialized will NOT update the existing database user's
              # password. You must manually run an SQL command:
              # docker exec -e PGPASSWORD=<old_pw> <container_name> psql -U plane -d plane -c "ALTER USER plane WITH PASSWORD '<new_pw>';"
              POSTGRES_PASSWORD = config.sops.placeholder.plane_postgres_password;
              POSTGRES_DB = "plane";
              PGDATA = pgdata;
            };
          };
          "plane-redis.env" = {
            restartUnits = [
              restart_units.plane-redis
              restart_units.plane-live
            ]
            ++ backend_units;
            content = mylib.toEnv { REDIS_URL = "redis://plane-redis:6379/"; };
          };
          "plane-mq.env" = {
            restartUnits = [ restart_units.plane-mq ];
            content = mylib.toEnv {
              RABBITMQ_DEFAULT_USER = "plane";
              RABBITMQ_DEFAULT_PASS = config.sops.placeholder.plane_rabbitmq_password;
              RABBITMQ_DEFAULT_VHOST = "plane";
            };
          };

          "plane-live.env" = {
            restartUnits = [ restart_units.plane-live ];
            content = mylib.toEnv {
              API_BASE_URL = "http://plane-api:8000";
              LIVE_SERVER_SECRET_KEY = config.sops.placeholder.plane-live_app_secret;
            };
          };
        };
    };

  virtualisation.oci-containers.containers = {
    plane-web = {
      image = "makeplane/plane-frontend:${app_release}";
      hostname = "web";
      dependsOn = [
        "plane-api"
        "plane-worker"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-space = {
      image = "makeplane/plane-space:${app_release}";
      hostname = "space";
      dependsOn = [
        "plane-api"
        "plane-worker"
        "plane-web"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-admin = {
      image = "makeplane/plane-admin:${app_release}";
      hostname = "admin";
      dependsOn = [
        "plane-api"
        "plane-web"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-live = {
      image = "makeplane/plane-live:${app_release}";
      hostname = "live";
      environmentFiles = with config.sops; [
        templates."plane-live.env".path
        templates."plane-redis.env".path
      ];
      dependsOn = [
        "plane-api"
        "plane-web"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-api = {
      image = "makeplane/plane-backend:${app_release}";
      hostname = "api";
      cmd = [ "./bin/docker-entrypoint-api.sh" ];
      environmentFiles = with config.sops; [
        templates."plane_app.env".path
        templates."plane-redis.env".path
        templates."plane-proxy.env".path
      ];
      volumes = [ "${path_prefix}/logs_api:/code/plane/logs" ] ++ backend_volumes;
      dependsOn = [
        "plane-db"
        "plane-redis"
        "plane-mq"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-worker = {
      image = "makeplane/plane-backend:${app_release}";
      cmd = [ "./bin/docker-entrypoint-worker.sh" ];
      environmentFiles = with config.sops; [
        templates."plane_app.env".path
        templates."plane-redis.env".path
        templates."plane-proxy.env".path
      ];
      volumes = [ "${path_prefix}/logs_worker:/code/plane/logs" ] ++ backend_volumes;
      dependsOn = [
        "plane-api"
        "plane-db"
        "plane-redis"
        "plane-mq"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-beat-worker = {
      image = "makeplane/plane-backend:${app_release}";
      cmd = [ "./bin/docker-entrypoint-beat.sh" ];
      environmentFiles = with config.sops; [
        templates."plane_app.env".path
        templates."plane-redis.env".path
        templates."plane-proxy.env".path
      ];
      volumes = [ "${path_prefix}/logs_beat-worker:/code/plane/logs" ] ++ backend_volumes;
      dependsOn = [
        "plane-api"
        "plane-db"
        "plane-redis"
        "plane-mq"
      ];
      extraOptions = [ "--network=plane" ];
    };

    plane-migrator = {
      image = "makeplane/plane-backend:${app_release}";
      cmd = [ "./bin/docker-entrypoint-migrator.sh" ];
      environmentFiles = with config.sops; [
        templates."plane_app.env".path
        templates."plane-redis.env".path
        templates."plane-proxy.env".path
      ];
      volumes = [ "${path_prefix}/logs_migrator:/code/plane/logs" ] ++ backend_volumes;
      dependsOn = [
        "plane-db"
        "plane-redis"
      ];
      extraOptions = [ "--network=plane" ];
    };

    # TODO: use host's postgresql, need merge db
    plane-db = {
      image = "postgres:15.7-alpine";
      cmd = [
        "postgres"
        "-c"
        "max_connections=1000"
      ];
      environmentFiles = [ config.sops.templates."plane-db.env".path ];
      volumes = [ "${path_prefix}/pgdata:${pgdata}" ];
      extraOptions = [ "--network=plane" ];
    };

    plane-redis = {
      image = "valkey/valkey:7.2.11-alpine";
      volumes = [ "${path_prefix}/redisdata:/data" ];
      extraOptions = [ "--network=plane" ];
    };

    plane-mq = {
      image = "rabbitmq:3.13.6-management-alpine";
      environmentFiles = [ config.sops.templates."plane-mq.env".path ];
      volumes = [ "${path_prefix}/rabbitmq_data:/var/lib/rabbitmq" ];
      extraOptions = [ "--network=plane" ];
    };

    # If you remove it, you will have to expose 6 different containers to the host
    # and write multiple path-based routers (/api/*, /god-mode/*, /spaces/*,
    # /live/*, /${BUCKET_NAME}/*, etc.). Furthmore this will likely break whenever
    # Plane updates their internal paths.
    plane-proxy = {
      image = "makeplane/plane-proxy:${app_release}";
      environmentFiles = [ config.sops.templates."plane-proxy.env".path ];
      ports = [ "127.0.0.1:8082:80" ];
      volumes = [
        "${path_prefix}/proxy_config:/config"
        "${path_prefix}/proxy_data:/data"
      ];
      dependsOn = [
        "plane-web"
        "plane-api"
        "plane-space"
        "plane-admin"
        "plane-live"
      ];
      extraOptions = [ "--network=plane" ];
    };
  };

  systemd.services = lib.mkMerge (
    lib.singleton {
      podman-network-plane = {
        path = [ config.virtualisation.podman.package ];
        wantedBy = [ "multi-user.target" ];
        # Adding script to handle "network already exists" safely
        script = "podman network exists plane || podman network create plane";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = "yes";
          ExecStop = "${config.virtualisation.podman.package}/bin/podman network rm -f plane";
        };
      };
    }
    ++ map (s: { ${lib.removeSuffix ".service" s}.unitConfig.RequiresMountsFor = mount_path; }) (
      lib.mapAttrsToList (_: v: v) restart_units
    )
  );

  services.traefik.dynamicConfigOptions.http = {
    routers.plane = {
      rule = "Host(`plane.${const.domain}`)";
      entryPoints = [ "websecure" ];
      service = "plane";
      tls = { };
    };
    services.plane.loadBalancer.servers = [ { url = "http://127.0.0.1:8082"; } ];
  };
}
