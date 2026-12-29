{ const, lib, ... }:
{
  programs.helix.languages.language = lib.singleton {
    name = "nix";
    auto-format = true;
    formatter = {
      command = "nixfmt";
      args = [ "--width=${toString const.lineWidth.hard}" ];
    };
  };
}
