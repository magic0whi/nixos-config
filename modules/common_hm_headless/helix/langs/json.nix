{ lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "json";
    auto-format = false;
  };
}
