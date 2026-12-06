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
      # NOTE: Telemetry is an account-level preference configured via /config.
    };
    context.AGENTS = builtins.readFile (agent-skills + "/AGENTS.md");
    skills = agent-skills + "/skills";
    permissions.allow = [
      "mcp(*)"
      "command(git diff)"
      "command(git st)"
      "command(gitdf)"
      "command(git ls)"

    ];
  };
}
