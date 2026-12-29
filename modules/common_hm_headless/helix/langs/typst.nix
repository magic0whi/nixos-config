{ const, lib, ... }:
{
  programs.helix.languages = {
    language = lib.singleton {
      name = "typst";
      auto-format = true;
      formatter = {
        command = "typstyle";
        args = [
          "--line-width"
          "${toString const.lineWidth.hard}"
          # Wrap to line width, default `none` leave untouched
          "--wrap-text=fill"
        ];
      };
      language-servers = [ "tinymist" ];
    };
    language-server.tinymist.config = {
      # Default formatter is typstyle
      formatterPrintWidth = const.lineWidth.hard;
      # Wrap to line width, default `none` leave untouched
      formatterProseWrap = "fill";
      # Typst live preview, open http://127.0.0.1:23635 in a browser
      # Ref: https://myriad-dreamin.github.io/tinymist/feature/preview.html#label-Running%20preview%20server%20in%20background%20(Since%20Tinymist%20v0.13.6)
      preview.background = {
        enabled = true;
        args = [
          "--data-plane-host=127.0.0.1:23635"
          "--invert-colors=never"
        ];
      };
    };
  };
}
