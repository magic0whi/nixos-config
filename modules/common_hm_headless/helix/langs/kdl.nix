{ lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "kdl";
    indent = {
      tab-width = 2;
      unit = "  ";
    };
  };
}
