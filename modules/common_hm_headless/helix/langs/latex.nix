{ lib, pkgs, ... }:
{
  programs.helix.languages = {
    language = lib.singleton {
      name = "latex";
      auto-format = true;
      formatter = {
        # command = "tex-fmt";
        # args = [ "--stdin" ];
        command = "latexindent";
        args = [ "-m" ];
      };
      language-servers = [
        "texlab"
        "ltex"
      ];
    };
    language-server.texlab.config.texlab = {
      # NOTE: Use formatter on texlab causes lose cursor position lint
      # formatterLineLength = const.lineWidth.hard;
      # latexFormatter = "tex-fmt";
      chktex = {
        onOpenAndSave = true;
        onEdit = true;
      };
      forwardSearch =
        if pkgs.stdenv.hostPlatform.isDarwin then
          {
            # SyncTeX for Darwin/NixOS
            executable = "sioyek";
            args = [
              "--reuse-window"
              "--execute-command"
              "toggle_synctex"
              "--inverse-search"
              ''texlab inverse-search -i "%%1" -l %%2''
              "--forward-search-file"
              "%f" # %f is the source file
              "--forward-search-line"
              "%l" # %l is the line number in the source file
              "%p" # %p is the path to the generated PDF file
            ];
          }
        else
          {
            executable = "zathura";
            args = [
              "--synctex-forward"
              "%l:1:%f"
              "%p"
            ];
          };
      build =
        let
          output_dir = "output";
        in
        {
          executable = "latexmk";
          args = [
            "-cd"
            "-pdflua"
            "-halt-on-error"
            "-interaction=nonstopmode"
            "-synctex=1"
            "-outdir=${output_dir}"
            "%f"
          ];
          auxDirectory = output_dir;
          logDirectory = output_dir;
          pdfDirectory = output_dir;
          # executable = "tectonic";
          # args = [
          #   "-X" # Use experimental V2 interface
          #   "compile"
          #   "%f"
          #   "--synctex"
          #   "--keep-logs"
          #   "--keep-intermediates"
          #   "--outdir=output"
          # ];
          onSave = true;
          forwardSearchAfter = true;
        };
    };
  };
}
