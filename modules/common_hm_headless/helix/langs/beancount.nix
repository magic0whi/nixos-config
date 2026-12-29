{ lib, pkgs, ... }:
{
  programs.helix.languages = {
    language = lib.singleton {
      name = "beancount";
      auto-format = true;
      # Avoid the LSP formatter: 1.9.2 drops the comma in multi-currency
      # `open` directives, which then fails bean-check.
      formatter = {
        # Helix feeds formatters on stdin, but beancount 3's bean-format needs a filename.
        command = lib.getExe' pkgs.beancount "bean-format";
        args = [ "-" ];
      };
    };
    language-server.beancount-language-server.config = {
      journal_file = "main.bean";
      completion.fuzzy_match_accounts = true;
      diagnosticFlags = [ "!" ]; # Surface incompleted transcation as warning
    };
  };
}
