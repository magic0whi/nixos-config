{ agent-skills, ... }: {
  home.persistence."/persistent".directories = [ ".gemini" ];
  home.file.".gemini/antigravity-cli/settings.json".force = true;
  programs.antigravity-cli = {
    enable = true;
    enableMcpIntegration = true;
    settings = {
      allowNonWorkspaceAccess = true;
      context.fileName = [ "AGENTS.md" ];
      notifications = true;
      altScreenMode = "always"; # full screen rendering mode
      # Antigravity uses an internal Go namespace sandbox (exebox) over CLONE_NEWUSER | CLONE_NEWNS
      # that bind-mounts standard FHS paths (/usr, /bin, /lib, /lib64, /etc, /tmp), not /nix/store.
      # Because pkgs.antigravity-cli is patched with autoPatchelfHook (PT_INTERP -> /nix/store/.../ld-linux-x86-64.so.2),
      # sandboxed child processes fail with ENOENT before the urpc handshake ("connection reset by peer").
      # Keep Terminal Sandbox disabled on NixOS and use toolPermission = "request-review" + allowlist/denylist instead.
      enableTerminalSandbox = false;
      showFeedbackSurvey = false;
      # NOTE: Telemetry is an account-level preference configured via /config.
    };
    context.AGENTS = builtins.readFile (agent-skills + "/AGENTS.md");
    skills = agent-skills + "/skills";
    permissions.allow = [ "mcp(*)" ];
  };
}
