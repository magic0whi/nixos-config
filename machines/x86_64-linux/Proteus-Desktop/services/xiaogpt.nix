{
  mySecrets,
  config,
  const,
  mylib,
  ...
}:
{
  sops =
    let
      restartUnits = [ "${config.virtualisation.oci-containers.containers.xiaogpt.serviceName}.service" ];
      sopsFile = mySecrets.${config.networking.hostName}."xiaogpt.sops.yaml";
    in
    {
      secrets = {
        xiaogpt_mi_user = { inherit sopsFile restartUnits; };
        xiaogpt_mi_pass = { inherit sopsFile restartUnits; };
        xiaogpt_mi_did = { inherit sopsFile restartUnits; };
        llama-server_api_key = {
          sopsFile = mySecrets.services."llama-server.sops.yaml";
          inherit restartUnits;
        };
      };
      templates."xiaogpt.yaml" = {
        inherit restartUnits;
        # Ref: https://github.com/yihong0618/xiaogpt/blob/main/xiao_config.yaml.example
        content = mylib.toYAML {
          hardware = "L05C";
          account = config.sops.placeholder.xiaogpt_mi_user;
          password = config.sops.placeholder.xiaogpt_mi_pass;
          mi_did = config.sops.placeholder.xiaogpt_mi_did;
          # L05C does not support ubus, playback status queries, or non-stock TTS
          use_command = true;
          mute_xiaoai = true;
          stream = false;
          tts = "mi";

          model = "openai:gpt-oss-20b";
          api_base = "https://llama.${const.domain}/v1";
          api_format = "chat";
          api_key = config.sops.placeholder.llama-server_api_key;
          gpt_options.reasoning_effort = "low";
        };
      };
    };

  virtualisation.oci-containers.containers.xiaogpt = {
    # Ref: https://hub.docker.com/r/yihong0618/xiaogpt
    image = "yihong0618/xiaogpt@sha256:ed9a3cca08e512ea40f32e71cd30fc1182aca98f209618b9725e001b81928d40";
    cmd = [
      "--config"
      "/etc/xiaogpt/config.yaml"
    ];
    environment = {
      SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
      REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
    };
    volumes = [
      "${const.storagePath}/xiaogpt:/config"
      "${config.sops.templates."xiaogpt.yaml".path}:/etc/xiaogpt/config.yaml:ro"
      "${config.security.pki.caBundle}:/etc/ssl/certs/ca-certificates.crt:ro"
    ];
  };
}
