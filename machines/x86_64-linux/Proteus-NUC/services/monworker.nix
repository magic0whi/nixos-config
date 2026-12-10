# Ref: https://github.com/monbooru/monworker
# Ref: https://monbooru.github.io/mondocs/advanced/workers.html#a-remote-machine
#
# TIP: In Monbooru, add each worker under Settings -> Auto-Tagger ->
# "monbooru reaches the worker"
{
  config,
  const,
  lib,
  mylib,
  mySecrets,
  ...
}:
let
  hostname = config.networking.hostName;
  use_cuda = config.hardware.nvidia.compute.enable;
  containers = config.virtualisation.oci-containers.containers;

  data_path = "/srv/monworker";

  cuda_port = toString 8457;
  igpu_port = toString 8458;
in
{
  vars.hostAddrs.${hostname}.easytier.subdomains =
    let
      subs = [
        "monworker-cuda"
        "monworker-igpu"
      ];
    in
    {
      A = subs;
      AAAA = subs;
    };

  hardware.nvidia-container-toolkit.enable = use_cuda;

  systemd.tmpfiles.settings."10-monworker-dirs" =
    lib.genAttrs
      (builtins.concatMap
        (name: [
          "${name}/models"
          "${name}/config"
        ])
        [
          "monworker-cuda"
          "monworker-igpu"
        ]
      )
      (path: {
        d = {
          user = const.username;
          group = "storage";
          mode = "0775";
        };
      });

  sops.secrets.monworker_token = {
    sopsFile = mySecrets + "/${hostname}/monworker.sops.yaml";
    restartUnits = with containers; [
      monworker-cuda.serviceName
      monworker-igpu.serviceName
    ];
  };

  sops.templates = {
    "monworker-cuda.env" = {
      content = mylib.toEnv { MONWORKER_TOKEN = config.sops.placeholder.monworker_token; };
      restartUnits = [ containers.monworker-cuda.serviceName ];
    };
    "monworker-igpu.env" = {
      content = mylib.toEnv { MONWORKER_TOKEN = config.sops.placeholder.monworker_token; };
      restartUnits = [ containers.monworker-igpu.serviceName ];
    };
  };

  virtualisation.oci-containers.containers =
    let
      shared_cfg = {
        user = "${toString config.users.users.${const.username}.uid}:${toString config.users.groups.storage.gid}";
        environment = {
          MONWORKER_MODELS = "/models";
          MONWORKER_CONFIG = "/config/monworker.toml";
          HOME = "/config";
        };
        extraOptions = [
          "--security-opt=no-new-privileges:true"
          "--cap-drop=ALL"
        ];
      };
    in
    {
      monworker-cuda = lib.mkMerge [
        shared_cfg
        {
          # v1.0.4-cuda
          image = "ghcr.io/monbooru/monworker@sha256:5dde8d924e1d6c6f90948010dc817d1e2e1aa2466ca6117f3d596679211a7f60";
          ports = [ "127.0.0.1:${cuda_port}:8457" ];
          environmentFiles = [ config.sops.templates."monworker-cuda.env".path ];
          environment = {
            MONWORKER_NAME = "${hostname}-cuda";
            MONWORKER_PROVIDER = "cuda";
            MONWORKER_IDLE_MINUTES = "0"; # Release 30s after job
            CUDA_CACHE_PATH = "/config/.nv-cache";
          };
          volumes =
            let
              path = data_path + "/cuda";
            in
            [
              "${path}/models:/models"
              "${path}/config:/config"
            ];
          extraOptions = [ "--device=nvidia.com/gpu=all" ];
        }
      ];

      monworker-igpu = lib.mkMerge [
        shared_cfg
        {
          # v1.0.4-openvino
          image = "ghcr.io/monbooru/monworker@sha256:7fbc7e5233faf7b7714042d86650b0f8ed34e89be20e32458144a1a6afc462d6";
          # The image runs as uid 1000, the owner of the data dirs.
          ports = [ "127.0.0.1:${igpu_port}:8457" ];
          environmentFiles = [ config.sops.templates."monworker-igpu.env".path ];
          environment = {
            MONWORKER_NAME = "${hostname}-igpu";
            MONWORKER_PROVIDER = "openvino";
            # Default 15, OpenVINO compiles the graph on first load; keep the session warm
            # rather than paying that again after every job.
            MONWORKER_IDLE_MINUTES = "120";
            MONWORKER_PARALLEL = "1"; # One inference at a time on the shared iGPU
          };
          volumes =
            let
              path = data_path + "/igpu";
            in
            [
              "${path}/models:/models"
              "${path}/config:/config"
            ];
          extraOptions = [ "--device=/dev/dri" ];
        }
      ];
    };

  systemd.services.${containers.monworker-cuda.serviceName}.after = [ "nvidia-container-toolkit-cdi-generator.service" ];

  services.traefik.dynamicConfigOptions.http = {
    routers = {
      monworker-cuda = {
        rule = "Host(`monworker-cuda.${const.domain}`)";
        entryPoints = [ "websecure" ];
        service = "monworker-cuda";
        tls = { };
      };
      monworker-igpu = {
        rule = "Host(`monworker-igpu.${const.domain}`)";
        entryPoints = [ "websecure" ];
        service = "monworker-igpu";
        tls = { };
      };
    };
    services = {
      monworker-cuda.loadBalancer.servers = [ { url = "http://127.0.0.1:${cuda_port}"; } ];
      monworker-igpu.loadBalancer.servers = [ { url = "http://127.0.0.1:${igpu_port}"; } ];
    };
  };
}
