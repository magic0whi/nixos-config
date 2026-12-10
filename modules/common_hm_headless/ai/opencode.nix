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
    # V2 `providers` next to the legacy V1 `provider` block above; the schema
    # accepts both, and `cpa_token` is the same client key the gateway itself is
    # rendered with.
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
        # CPA fronts a Command Code account, so key the provider by
        # the catalog ID `commandcode`: OpenCode then inherits its model list from
        # models.dev instead of naming every CPA model here.
        providers.commandcode = {
          name = "CLIProxyAPI";
          settings = {
            baseURL = "http://127.0.0.1:8317/v1";
            apiKey = "{file:${config.sops.secrets.cpa_token.path}}";
          };
        };
        # CPA aggregates several upstreams and reports each model's
        # `owned_by` in `/v1/models`; OpenCode only inherits a catalog for
        # providers keyed by that catalog's ID.
        providers.opencode-go = {
          name = "CLIProxyAPI";
          settings = {
            baseURL = "http://127.0.0.1:8317/v1";
            apiKey = "{file:${config.sops.secrets.cpa_token.path}}";
          };
        };
      }
    ];
  };
}
