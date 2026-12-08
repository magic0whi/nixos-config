# Remote ONNX auto-tagging worker for Monbooru (hosted on Proteus-Desktop)
#
# Ref: https://github.com/monbooru/monworker
# Ref: https://monbooru.github.io/mondocs/advanced/workers.html
#
# NOTE: On first start, approve the worker pairing in Monbooru under
# Settings -> Auto-Tagger -> Workers, then download tagger models into `/srv/monworker/models`.
{
  config,
  const,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;
  use_cuda = config.hardware.nvidia.compute.enable;
  data_path = "/srv/monworker";
  port = toString 8457;
  et_v4 = config.vars.hostAddrs.${hostname}.easytier.ipv4NoCidr;
in
{
  hardware.nvidia-container-toolkit.enable = use_cuda;

  systemd.tmpfiles.settings."10-monworker-dirs" =
    let
      dir = {
        user = const.username;
        group = "storage";
        mode = "0775";
      };
    in
    {
      ${data_path}.d = dir;
      "${data_path}/models".d = dir;
      "${data_path}/config".d = dir;
    };

  virtualisation.oci-containers.containers.monworker = {
    image =
      if use_cuda then
        # latest-cuda (v1.0.4)
        "ghcr.io/monbooru/monworker@sha256:5dde8d924e1d6c6f90948010dc817d1e2e1aa2466ca6117f3d596679211a7f60"
      else
        # latest (v1.0.4)
        "ghcr.io/monbooru/monworker@sha256:89d996587d91844b35e9c09a1cb3f2629f94f830c6ab734bf01dfea3432d4bbb";
    user = "${toString config.users.users.${const.username}.uid}:${toString config.users.groups.storage.gid}";
    # Bind only to the private Easytier IPv4 so only mesh peers can reach the worker
    ports = [ "${et_v4}:${port}:8457" ];
    environment = {
      MONWORKER_MONBOORU_URL = "http://${
        const.networking.allHostAddrs.${const.networking.findFirstHostBySubdomain "monbooru"}.easytier.ipv4NoCidr
      }:8455";
      MONWORKER_ADVERTISE = "http://${et_v4}:${port}";
      MONWORKER_NAME = hostname;
      MONWORKER_PROVIDER = if use_cuda then "cuda" else "cpu";
      MONWORKER_MODELS = "/models";
      MONWORKER_CONFIG = "/config/monworker.toml";
      MONWORKER_IDLE_MINUTES = "15";
      CUDA_CACHE_PATH = "/config/.nv-cache";
      HOME = "/config";
    };
    volumes = [
      "${data_path}/models:/models"
      "${data_path}/config:/config"
    ];
    extraOptions = [
      "--security-opt=no-new-privileges:true"
      "--cap-drop=ALL"
    ]
    ++ lib.optionals use_cuda [ "--device=nvidia.com/gpu=all" ];
  };

  systemd.services.${config.virtualisation.oci-containers.containers.monworker.serviceName} = {
    after = [ "easytier-online.service" ] ++ lib.optionals use_cuda [ "nvidia-container-toolkit-cdi-generator.service" ];
    wants = [ "easytier-online.service" ];
  };
}
