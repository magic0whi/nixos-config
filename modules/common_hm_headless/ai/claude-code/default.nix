{
  mySecrets,
  agent-skills,
  config,
  lib,
  ...
}:
{
  sops.secrets.claude-code_token.sopsFile = mySecrets + "/services/claude-code.sops.yaml";

  # Move CC's global state file `~/.claude.json` into ~/.claude/
  home.sessionVariables.CLAUDE_CONFIG_DIR = config.programs.claude-code.configDir;
  home.persistence."/persistent".directories = [ ".claude" ];

  programs.zsh.initContent = lib.mkAfter (
    with config.sops.secrets;
    ''
      if [[ -r ${claude-code_token.path} ]]; then
        export CLAUDE_CODE_OAUTH_TOKEN="$(<"${claude-code_token.path}")"
      fi
    ''
  );

  programs.claude-code = {
    enable = true;
    enableMcpIntegration = true;
    context = builtins.readFile (agent-skills + "/AGENTS.md"); # ~/.claude/CLAUDE.md
    skills = agent-skills + "/skills";

    # ~/.claude/settings.json
    settings = {
      model = "opus";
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
    };
  };
}
