{
  mypkg,
  pkgs,
  xdgRel,
  ...
}:
{
  home = {
    persistence."/persistent".directories = [ "${xdgRel.configHome}/Antigravity" ];
    packages = [ pkgs.antigravity-hub ];
    file.".gemini/config/skills.json".text = builtins.toJSON {
      entries = [ { path = mypkg.agent-skills.outPath; } ];
    };
  };
  xdg.mimeApps.defaultApplications."x-scheme-handler/antigravity" = [ "antigravity-hub.desktop" ];
}
