{
  mySecrets,
  agent-skills,
  config,
  lib,
  pkgs,
  ...
}:
let
  cpaCfg = config.services.cliProxyAPI;
  magpieCfg = config.services.magpie;
  useClaudeCodeToken = !(cpaCfg.enable || magpieCfg.enable);
in
{
  sops.secrets = lib.mkIf useClaudeCodeToken {
    claude-code_token.sopsFile = mySecrets + "/services/claude-code.sops.yaml";
  };
  programs.zsh.initContent = lib.mkIf useClaudeCodeToken (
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
    package = pkgs.llm-agents.claude-code;
    enableMcpIntegration = true;
    context = builtins.readFile (agent-skills + "/AGENTS.md"); # ~/.claude/CLAUDE.md
    skills = agent-skills + "/skills";

    # ~/.claude/settings.json
    mutableSettings = config.services.magpie.enable;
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
          DISABLE_ERROR_REPORTING = "1";
        };
      }
      (lib.mkIf cpaCfg.enable {
        # Dynamically retrieve the api key, note this is different than the CLAUDE_CODE_OAUTH_TOKEN
        apiKeyHelper = "cat ${config.sops.secrets.cpa_token.path}";
        env = rec {
          ANTHROPIC_BASE_URL = cpaCfg.url;
          ANTHROPIC_DEFAULT_FABLE_MODEL = "gemini-4-carbon";
          ANTHROPIC_DEFAULT_OPUS_MODEL = "moonshotai/kimi-k3.1-pro";
          ANTHROPIC_DEFAULT_SONNET_MODEL = "DeepSeek-V4.1-Flash";
          ANTHROPIC_DEFAULT_HAIKU_MODEL = "beam-contributor";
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
