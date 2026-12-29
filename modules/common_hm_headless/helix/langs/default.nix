{ mylib, ... }:
{
  imports = mylib.scanPath ./.;

  # For debug
  # xdg.configFile."helix/languages.toml".source =
  #   config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Works/test/helix_lanaguages.toml";
}
