{ agent-skills, ... }: {
  home.persistence."/persistent".directories = [ ".gemini" ];
  programs.antigravity-cli = {
    enable = true;
    enableMcpIntegration = true;
    settings = {
      allowNonWorkspaceAccess = true;
      context.fileName = [ "AGENTS.md" ];
    };
    context.AGENTS = builtins.readFile (agent-skills + "/AGENTS.md");
    skills = agent-skills + "/skills";
    permissions.allow = [ "mcp(*)" ];
  };
}
