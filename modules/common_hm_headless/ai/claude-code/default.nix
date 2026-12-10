{
  mySecrets,
  agent-skills,
  config,
  lib,
  ...
}:
let
  useCPA = config.services.cliProxyAPI.enable;
in
{
  sops.secrets.claude-code_token.sopsFile = lib.mkIf useCPA (mySecrets + "/services/claude-code.sops.yaml");
  programs.zsh.initContent = lib.mkIf (!useCPA) (
    lib.mkAfter ''
      if [[ -r ${config.sops.secrets.claude-code_token.path} ]]; then
        export CLAUDE_CODE_OAUTH_TOKEN="$(<"${config.sops.secrets.claude-code_token.path}")"
      fi
    ''
  );

  # Move CC's global state file `~/.claude.json` into ~/.claude/
  home.sessionVariables.CLAUDE_CONFIG_DIR = config.programs.claude-code.configDir;
  home.persistence."/persistent".directories = [ ".claude" ];

  programs.claude-code = {
    enable = true;
    enableMcpIntegration = true;
    context = builtins.readFile (agent-skills + "/AGENTS.md"); # ~/.claude/CLAUDE.md
    skills = agent-skills + "/skills";

    # ~/.claude/settings.json
    settings = lib.mkMerge [
      {
        model = "sonnet";
        effortLevel = "high";
        feedbackSurveyRate = 0;
        tui = "fullscreen";
        enabledPlugins."marimo-pair@marimo-pair" = true;
        extraKnownMarketplaces.marimo-pair.source = {
          source = "github";
          repo = "marimo-team/marimo-pair";
        };
        env = {
          CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
          DISABLE_TELEMETRY = "1";
        };
      }
      (lib.mkIf useCPA {
        # Dynamically retrieve the api key, note this is different than the CLAUDE_CODE_OAUTH_TOKEN
        apiKeyHelper = "cat ${config.sops.secrets.cpa_token.path}";
        env = rec {
          ANTHROPIC_BASE_URL = "http://127.0.0.1:8317";
          ANTHROPIC_DEFAULT_FABLE_MODEL = "gemini-4-carbon";
          ANTHROPIC_DEFAULT_OPUS_MODEL = "MiniMaxAI/MiniMax-M3";
          ANTHROPIC_DEFAULT_SONNET_MODEL = "deepseek/deepseek-v4.1-flash";
          ANTHROPIC_DEFAULT_HAIKU_MODEL = "gemini-4-hydrogen";
          CLAUDE_CODE_MAX_CONTEXT_TOKENS = "1048576";
          CLAUDE_CODE_MAX_OUTPUT_TOKENS = "128000";
          # Unknown-model max output default is 32000
          # CPA does not pass auto mode's server-side classifier review through (the
          # `safeguards` body field and the `safeguard_results` reply), so every checked
          # action came back `server_no_result` and stalled on a manual prompt. Turning
          # the server review off makes CC send its own classifier request instead; that
          # request goes through CPA like any other and resolves to the Sonnet alias.
          CLAUDE_CODE_AUTO_MODE_SERVER = "0";
          CLAUDE_CODE_AUTO_MODE_MODEL = ANTHROPIC_DEFAULT_SONNET_MODEL;
        };
      })
    ];
  };
}
