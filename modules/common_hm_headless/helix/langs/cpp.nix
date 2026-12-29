{ lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "cpp";
    auto-format = true;
  };
}
