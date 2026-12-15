# STUB: No-op
{ lib, ... }:
{
  options.home.persistence = lib.mkOption {
    type =
      with lib.types;
      attrsOf (submodule {
        freeformType = attrsOf unspecified;
        options = {
          directories = lib.mkOption {
            type = listOf anything;
            default = [ ];
          };
          files = lib.mkOption {
            type = listOf anything;
            default = [ ];
          };
        };
      });
    default = { };
    description = "Ignored on darwin.";
  };
}
