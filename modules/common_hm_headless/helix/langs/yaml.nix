{ lib, ... }:
{
  programs.helix.languages = {
    language = lib.singleton {
      name = "yaml";
      formatter = {
        command = "prettier";
        args = [
          "--parser"
          "yaml"
        ];
      };
    };
    language-server.yaml-language-server.config.yaml.format.singleQuote = true;
  };
}
