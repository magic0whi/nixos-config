{
  inputs,
  mySecrets,
  mypkg,
  config,
  lib,
  pkgs,
  ...
}:
let
  useClaudeCodeToken = !config.services.magpie.enable;
in
{
  sops.secrets = lib.mkIf useClaudeCodeToken {
    claude-code_token.sopsFile = mySecrets.services."claude-code.sops.yaml";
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
    context = builtins.readFile (inputs.agent-skills + "/AGENTS.md"); # ~/.claude/CLAUDE.md
    skills = mypkg.agent-skills.outPath;

    # ~/.claude/settings.json
    mutableSettings = config.services.magpie.enable;
    settings = {
      model = "opus";
      effortLevel = "high";
      feedbackSurveyRate = 0;
      tui = "fullscreen";
      env = {
        # Don't terminate tasks on memory pressure
        CLAUDE_CODE_DISABLE_BG_SHELL_PRESSURE_REAP = "1";
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        DISABLE_ERROR_REPORTING = "1";
        DISABLE_TELEMETRY = "1";
      };
      autoMode = import (inputs.agent-skills + "/claude-code-auto.nix");
    };
  };
}
