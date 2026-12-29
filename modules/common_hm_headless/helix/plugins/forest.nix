{ pkgs, ... }:
{
  programs.helix.plugins = { inherit (pkgs.helixPlugins) forest-hx; };

  # `init.scm` is a `lines` option, so each plugin module appends its own snippet.
  xdg.configFile."helix/init.scm".text = ''
    (require "forest/forest.scm")
    (require (only-in "helix/keymaps.scm" keymap))

    (forest-set-style! 'snacks)
    (keymap (global) (normal (space (e ":forest-open"))))
  '';
}
