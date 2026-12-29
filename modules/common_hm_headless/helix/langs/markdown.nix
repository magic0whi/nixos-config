{ const, lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "markdown";
    auto-format = true;
    text-width = const.lineWidth.hard;
    soft-wrap = {
      enable = true;
      wrap-at-text-width = true;
    };
    formatter = {
      command = "prettier";
      args = [
        "--parser"
        "markdown"
        "--prose-wrap"
        "always"
        "--print-width"
        "${toString const.lineWidth.hard}"
      ];
    };
    language-servers = [
      "marksman"
      "ltex"
    ];
  };
}
