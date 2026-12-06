{
  pkgs,
  xdgRel,
  agent-skills,
  ...
}:
{
  home = {
    persistence."/persistent".directories = [ "${xdgRel.configHome}/Antigravity" ];
    packages = [ pkgs.antigravity-hub ];
    file.".gemini/config/skills.json".text = builtins.toJSON { entries = [ { path = agent-skills + "/skills"; } ]; };
  };
  xdg.mimeApps.defaultApplications."x-scheme-handler/antigravity" = [ "antigravity-hub.desktop" ];
}
