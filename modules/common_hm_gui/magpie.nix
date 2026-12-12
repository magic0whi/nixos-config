{ pkgs, ... }:
{
  services.magpie.package = pkgs.magpie; # The desktop app instead of the terminal build
}
