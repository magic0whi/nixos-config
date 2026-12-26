{
  config,
  const,
  lib,
  pkgs,
  ...
}:
{
  # For debug
  # xdg.configFile."helix/languages.toml".source =
  #   config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Works/test/helix_lanaguages.toml";

  programs.helix = {
    enable = true;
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
    languages = {
      language = [
        {
          name = "nix";
          auto-format = true;
          formatter = {
            command = "nixfmt";
            args = [ "--width=${toString const.lineWidth.hard}" ];
          };
        }
        {
          name = "cpp";
          auto-format = true;
        }
        {
          name = "just";
          indent = {
            tab-width = 2;
            unit = "  ";
          };
        }
        {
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
        }
        {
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
        }
        {
          name = "json";
          auto-format = false;
        }
        {
          name = "kdl";
          indent = {
            tab-width = 2;
            unit = "  ";
          };
        }
        {
          name = "beancount";
          auto-format = true;
          # Avoid the LSP formatter: 1.9.2 drops the comma in multi-currency
          # `open` directives, which then fails bean-check.
          formatter = {
            # Helix feeds formatters on stdin, but beancount 3's bean-format needs a
            # filename.
            command = lib.getExe' pkgs.beancount "bean-format";
            args = [ "-" ];
          };
        }
        {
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
        }
        {
          name = "yaml";
          formatter = {
            command = "prettier";
            args = [
              "--parser"
              "yaml"
            ];
          };
        }
      ];
      language-server = {
        yaml-language-server.config.yaml.format.singleQuote = true;
        ruff.config.settings.lineLength = 120;
        tinymist.config = {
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
        beancount-language-server.config = {
          journal_file = "main.bean";
          completion.fuzzy_match_accounts = true;
          diagnosticFlags = [ "!" ]; # Surface incompleted transcation as warning
        };
        ltex = {
          command = "ltex-ls-plus";
          config.ltex = {
            # language = "zh-CN"; # default "en-US"
            hiddenFalsePositives.en-US = [
              ''{"rule": "UPPERCASE_SENTENCE_START", "sentence": "^[a-z][a-z0-9-_]+$"}''
            ];
            dictionary = fromTOML (builtins.readFile ./ltex-dict.toml);
          };
        };
        texlab.config.texlab = {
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
    };
  };
}
