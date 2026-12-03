{ pkgs, xdgRel, ... }:
{
  home = {
    persistence."/persistent".directories = [ "${xdgRel.configHome}/Antigravity" ];
    packages = [ pkgs.antigravity-hub ];
  };
  xdg.mimeApps.defaultApplications."x-scheme-handler/antigravity" = [ "antigravity-hub.desktop" ];
}
