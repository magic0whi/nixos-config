{
  config,
  const,
  inputs,
  lib,
  mypkg,
  pkgs,
  ...
}:
let
  cpaCfg = config.services.cliProxyAPI;
in
{
  home = {
    persistence."/persistent".directories = [ ".gemini" ];

    file = lib.mkIf (!config.programs.antigravity-cli.mutableSettings) {
      ".gemini/antigravity-cli/settings.json".force = true;
    };

    # Gateway mode replaces the built-in catalog with AGY_LLM_GATEWAY_MODELS, so
    # `model` has to name one of those IDs. `modelProvider` must stay unset:
    # when present agy takes the direct Gemini API path and ignores the gateway.
    sessionVariables = lib.mkIf cpaCfg.enable {
      AGY_LLM_GATEWAY_URL = cpaCfg.url;
      AGY_LLM_GATEWAY_WIRE_PROTOCOL = "genai";
      AGY_LLM_GATEWAY_MODELS = const.agyModels;
    };
  };

  programs.antigravity-cli = {
    enable = true;
    package = pkgs.llm-agents.antigravity-cli;
    enableMcpIntegration = true;
    mutableSettings = config.services.magpie.enable;
    # NOTE: Telemetry is an account-level preference configured via /config.
    settings = {
      allowNonWorkspaceAccess = true;
      context.fileName = [ "AGENTS.md" ];
      notifications = true;
      altScreenMode = "always"; # full screen rendering mode

      # Antigravity uses an internal Go namespace sandbox (exebox) over CLONE_NEWUSER | CLONE_NEWNS
      # that bind-mounts standard FHS paths (/usr, /bin, /lib, /lib64, /etc, /tmp), not /nix/store.
      # Because pkgs.antigravity-cli is patched with autoPatchelfHook (PT_INTERP -> /nix/store/.../ld-linux-x86-64.so.2),
      # sandboxed child processes fail with ENOENT before the urpc handshake ("connection reset by peer").
      # On macOS the Seatbelt sandbox (sandbox-exec) can't exec the Nix-provided shell either
      # ("execvp() of '/etc/profiles/per-user/<user>/bin/zsh' failed: Operation not permitted").
      # Keep Terminal Sandbox disabled and use toolPermission = "request-review" + allowlist/denylist instead.
      # NOTE:
      # - default false, antigravity automatically drop this when set to false
      # - agentMode "auto" automatically turns the terminal sandbox on regardless of enableTerminalSandbox
      #
      # enableTerminalSandbox = false;
      agentMode = "accept-edits";
      toolPermission = "always-proceed";

      showFeedbackSurvey = false;

      model = "gemini-4-hydrogen-medium";
    };

    context.AGENTS = builtins.readFile (inputs.agent-skills + "/AGENTS.md");
    skills = mypkg.agent-skills.outPath;
    permissions.allow = [
      "mcp(*)"
      "command(git diff)"
      "command(git st)"
      "command(gitdf)"
      "command(git ls)"
    ];
  };
}
