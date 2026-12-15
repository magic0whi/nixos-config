{
  const,
  lib,
  mylib,
  pkgs,
  xdgRel,
  ...
}:
{
  home.persistence."/persistent".directories = [
    "${xdgRel.dataHome}/direnv" # `direnv allow` approvals
    "${xdgRel.dataHome}/uv" # `uv` is from dev-flake
  ];
  ## BEGIN direnv.nix
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
  ## END direnv.nix
  ## BEGIN latex.nix
  # programs.tex-fmt = {
  #   enable = true;
  #   settings = with const.lineWidth; {
  #     wraplen = hard;
  #     wrapmin = hard;
  #     format-tables = true;
  #   };
  # };
  home.file.".indentconfig.yaml".text = ''
    paths:
      - ${pkgs.writeText "latexindent-mysettings.yaml" ''
        defaultIndent: "  "
        modifyLineBreaks:
          textWrapOptions:
            columns: ${toString const.lineWidth.hard}
        # Format the witharrows environment
        lookForAlignDelims:
          DispWithArrows: 1
          DispWithArrows*: 1
      ''}
  '';
  ## END latex.nix
  ## BEGIN pip.nix
  # Use mirror for pip install
  xdg.configFile."pip/pip.conf".text = mylib.toINI {
    global = {
      index-url = "https://mirror.nju.edu.cn/pypi/web/simple";
      format = "columns";
    };
  };
  ## END pip.nix
  ## START lsp.nix
  home.packages =
    (with pkgs; [
      bash-language-server
      vscode-json-languageserver
      yaml-language-server
      nixfmt-rs
      nixd
      taplo # TOML LSP
      kdlfmt
      prettier
    ])
    # NOTE: Requires bootstrap GHC
    ++ lib.optionals (!pkgs.stdenv.hostPlatform.isRiscV64) [ pkgs.marksman ];
  ## END lsp.nix
}
