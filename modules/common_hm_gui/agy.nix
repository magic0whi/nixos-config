{ pkgs, xdgRel, ... }: {
  home = {
    persistence."/persistent".directories = [ "${xdgRel.configHome}/Antigravity" ];
    packages = [ pkgs.antigravity-hub ];
  };
}
