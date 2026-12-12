{
  config,
  const,
  inputs,
  lib,
  mypkg,
  mySecrets,
  osConfig,
  pkgs,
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

  xdg.configFile = lib.mkIf (!config.programs.opencode.mutableSettings) {
    "opencode/cli.json".force = true;
    "opencode/opencode.json".force = true;
  };

  programs.opencode = {
    enable = true;
    package = pkgs.llm-agents.opencode;
    # NOTE:
    # OpenCode 2 rewrites cli.json/opencode.json from the TUI, replacing the managed
    # symlinks with regular files; the next switch then fails backing them up.
    # So avoid operations like toggle sidebar
    enableMcpIntegration = true;
    context = builtins.readFile (inputs.agent-skills + "/AGENTS.md");
    skills = mypkg.agent-skills.outPath;
    cli.debug.turn_tokens = "verbose";
    mutableSettings = config.services.magpie.enable;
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
      (lib.mkIf config.services.cliProxyAPI.enable {
        # V2 `providers`; the schema accepts both.
        # Key each CPA provider by its models.dev catalog ID so OpenCode
        # inherits that catalog's models
        providers =
          let
            shared_cfg = {
              name = "CLIProxyAPI";
              settings = {
                baseURL = config.services.cliProxyAPI.url + "/v1";
                apiKey = "{file:${config.sops.secrets.cpa_token.path}}";
              };
            };
          in
          {
            commandcode = shared_cfg;
            # CPA aggregates upstream catalogs (see `owned_by` in /v1/models):
            # match the catalog ID to inherit models.
            # NOTE: Console credentials override `apiKey` if signed in,
            # run `opencode auth logout` to logout
            opencode-go = shared_cfg;
          };
      })
    ];
  };
}
