{
  mySecrets,
  config,
  lib,
  pkgs,
  ...
}:
{
  ## BEGIN llama-server.nix
  sops.secrets.llama-server_api_token.sopsFile = mySecrets + "/services/llama-server.sops.yaml";

  # Tuned for 24 GB M4 Pro at GPT-OSS 20B's full native 128K context (OpenCode):
  # ~11.3 GiB weights (native MXFP4 MoE, 3.6B active) + 3.0 GiB f16 KV (12 full-attn
  # layers; other 12 are 128-tok SWA) + ~0.6 GiB scratch ≈ 14.9 GiB Metal.
  launchd.agents.llama-server = {
    enable = true;
    config = {
      ProgramArguments = lib.singleton (
        toString (
          pkgs.writeShellScript "llama-server" ''
            set -euo pipefail
            args=(
              -m ${
                # 12.11 GB native MXFP4 (official ggml-org conversion).
                # Mirror first (direct HF is ~1 MB/s here), HF as fallback.
                # sha256: 27cd6c432c7672cb812a92f611cf3ba7bbc35928262bb1e1253ff4ee6ae35901
                pkgs.fetchurl {
                  name = "gpt-oss-20b-MXFP4.gguf";
                  urls = [
                    "https://hf-mirror.com/ggml-org/gpt-oss-20b-GGUF/resolve/41e8a94d15d62070b36cf4553a0250717ecf46b8/gpt-oss-20b-MXFP4.gguf"
                    "https://huggingface.co/ggml-org/gpt-oss-20b-GGUF/resolve/41e8a94d15d62070b36cf4553a0250717ecf46b8/gpt-oss-20b-MXFP4.gguf"
                  ];
                  hash = "sha256-J81sQyx2csuBKpL2Ec87p7vDWSgmK7HhJT/07mrjWQE=";
                }
              }
              -a gpt-oss-20b # API model alias (/v1/models, matched by opencode.nix)
              --host 127.0.0.1 --port 8080 # loopback only; Traefik terminates TLS on :443
              --api-key-file ${config.sops.secrets.llama-server_api_token.path} # bearer token from sops
              -ngl 99 # offload all 24 MoE layers to Metal GPU
              -c 131072 # full native 128K context (3.0 GiB KV at unquantized f16)
              -np 1 # single slot so full context stays contiguous
              -fa on # flash attention (required for gpt-oss attention sinks + speed)
              -b 2048 -ub 1024 # balanced MoE prefill batch size for 24 GB unified RAM
              --cache-ram 1024 # cap host-RAM prompt-cache snapshots at 1 GiB (default 8 GiB)
              --jinja # Harmony multi-channel chat template (required for tool calls + analysis)
              --reasoning on # keep analysis channel enabled (format=auto -> reasoning_content)
              --chat-template-kwargs '{"reasoning_effort":"medium"}' # valid: low, medium, high
              --temp 1.0 --top-p 1.0 --top-k 0 # OpenAI/ggml-org recommended sampling for gpt-oss
              --sleep-idle-seconds 600 # unload weights + KV after 10 min idle, reload on next request
            )
            exec ${pkgs.llama-cpp}/bin/llama-server "''${args[@]}"
          ''
        )
      );
      KeepAlive = true;
      RunAtLoad = true;
      ThrottleInterval = 10;
      ProcessType = "Interactive"; # keep App Nap from throttling inference
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/llama-server.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/llama-server.log";
    };
  };
  ## END llama-server.nix
  ## BEGIN aerospace.nix
  programs.aerospace.settings.workspace-to-monitor-force-assignment = {
    "7" = [ "C340SCA" ];
    "8" = [ "C340SCA" ];
    "9" = [ "RTK UHD HDR" ];
    "0" = [ "RTK UHD HDR" ];
  };
  ## END aerospace.nix
  ## BEGIN mpv.nix
  programs.mpv.profiles.common = {
    vulkan-device = "Apple M4 Pro";
    ao = "avfoundation";
  };
  ## END mpv.nix
}
