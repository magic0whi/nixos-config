{
  config,
  const,
  pkgs,
  ...
}:
{
  programs.helix = {
    enable = true;
    defaultEditor = true;
    settings = {
      # fallback to gruvbox
      theme = if config.catppuccin.enable then "catppuccin-${const.catppuccin.flavor}" else "gruvbox";
      editor = {
        bufferline = "multiple";
        color-modes = true;
        cursorline = true;
        line-number = "relative";
        rulers = with const.lineWidth; [
          soft
          hard
        ];
        true-color = true;
        soft-wrap.enable = true;
        cursor-shape.insert = "bar";
        file-picker.hidden = false;
        indent-guides.render = true;
        statusline = {
          left = [
            "mode"
            "spinner"
            "file-name"
            "read-only-indicator"
            "file-modification-indicator"
          ];
          right = [
            "diagnostics"
            "version-control"
            "selections"
            "position"
            "file-encoding"
            "file-line-ending"
            "file-type"
          ];
        };
        whitespace.render = {
          space = "all";
          tab = "all";
          nbsp = "all";
          nnbsp = "all";
          newline = "none";
        };
      };
      keys = {
        insert."C-c" = "normal_mode";
        normal."C-r" = [
          ":config-reload"
          ":lsp-restart"
        ];
      };
    };
    # https://github.com/helix-editor/helix/issues/16431
    package = pkgs.helix.override {
      # Only fetch/build the grammars I actually use.
      # Ref: https://git.proteus.eu.org/proteus/nixpkgs/src/commit/3f31cacb09fb6d0677f74694c60c8e0eaa3f5863/pkgs/by-name/he/helix/grammars.json
      includeGrammarIf =
        grammar:
        builtins.elem grammar.name [
          "bash"
          "beancount"
          "bibtex"
          "c"
          "cmake"
          # The list of tags that get special colors lives in Helix's `runtime/queries/comment/highlights.scm`
          # https://github.com/helix-editor/helix/blob/master/runtime/queries/comment/highlights.scm.
          # Other highlights in the same file:
          # - `@user` mentions are colored.
          # - `#123` issue references are colored.
          # - URIs are colored as links.
          "comment"
          "cpp"
          "css"
          "csv"
          "diff"
          "git-rebase"
          "gitcommit"
          "hcl" # Terraform
          "html"
          "javascript"
          "jsdoc"
          "json"
          "just"
          "kdl"
          "latex"
          "markdown"
          "markdown_inline"
          "nix"
          "python"
          "regex"
          "rust"
          "toml"
          "tsx"
          "typescript"
          "typst"
          "xml"
          "yaml"
        ];
    };
  };
}
