{
  agent-skills,
  config,
  const,
  lib,
  mySecrets,
  osConfig,
  xdgRel,
  ...
}:
{
  sops.secrets.llama-server_api_token.sopsFile = mySecrets + "/services/llama-server.sops.yaml";

  home.persistence."/persistent".directories = [
    "${xdgRel.configHome}/opencode"
    "${xdgRel.dataHome}/opencode"
    "${xdgRel.stateHome}/opencode"
  ];

  xdg.configFile = {
    "opencode/cli.json".force = true;
    "opencode/opencode.json".force = true;
  };

  programs.opencode = {
    enable = true;
    # NOTE:
    # OpenCode 2 rewrites cli.json/opencode.json from the TUI, replacing the managed
    # symlinks with regular files; the next switch then fails backing them up.
    # So avoid operations like toggle sidebar
    enableMcpIntegration = true;
    context = builtins.readFile (agent-skills + "/AGENTS.md");
    skills = agent-skills + "/skills";
    cli.debug.turn_tokens = "verbose";
    # V2 `providers` (custom OpenAI-compatible) next to the legacy V1 `provider`
    # block below; the schema accepts both, and `cpa_token` is the same client key
    # the gateway itself is rendered with.
    settings = lib.mkMerge [
      {
        provider.llama-server = {
          npm = "@ai-sdk/openai-compatible";
          name = "llama-server";
          options = {
            baseURL =
              if osConfig.networking.hostName == "Proteus-MBP14M4P" then
                "http://127.0.0.1:8080/v1"
              else
                "https://llama.${const.domain}/v1";
            apiKey = "{file:${config.sops.secrets.llama-server_api_token.path}}";
          };
          models."gpt-oss-20b" = {
            name = "GPT-OSS 20B (MXFP4)";
            reasoning = true;
            tool_call = true;
            temperature = true;
            interleaved.field = "reasoning_content";
            limit = {
              context = 131072;
              output = 32768;
            };
          };
        };
      }
      {
        providers.cpa = {
          name = "CLIProxyAPI";
          env = [ "CPA_API_KEY" ];
          package = "@opencode/ai/providers/openai-compatible";
          settings = {
            baseURL = "http://127.0.0.1:8317/v1";
            apiKey = "{file:${config.sops.secrets.cpa_token.path}}";
          };
          models = {
            "deepseek-v4.1-flash" = {
              name = "DeepSeek V4.1 Flash";
              modelID = "deepseek/deepseek-v4.1-flash";
            };
            "minimax-m3" = {
              name = "MiniMax M3";
              modelID = "MiniMaxAI/MiniMax-M3";
            };
          };
        };
      }
    ];
  };
}
