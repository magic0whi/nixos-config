{ lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "just";
    indent = {
      tab-width = 2;
      unit = "  ";
    };
  };
}
