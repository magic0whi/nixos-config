# STUB: No-op
{ lib, ... }:
{
  options.environment.persistence = lib.mkOption {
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
          users = lib.mkOption {
            type = attrsOf (attrsOf unspecified);
            default = { };
          };
        };
      });
    default = { };
    description = "Ignored on darwin.";
  };
}
