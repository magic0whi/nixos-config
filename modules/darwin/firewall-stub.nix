# STUB: No-op
{ lib, ... }:
{
  options.networking.firewall = lib.mkOption {
    type =
      with lib.types;
      submodule {
        freeformType = attrsOf unspecified;
        options = {
          allowedTCPPorts = lib.mkOption {
            type = listOf port;
            default = [ ];
          };
          allowedUDPPorts = lib.mkOption {
            type = listOf port;
            default = [ ];
          };
          extraInputRules = lib.mkOption {
            type = lines;
            default = "";
          };
          trustedInterfaces = lib.mkOption {
            type = listOf str;
            default = [ ];
          };
        };
      };
    default = { };
    description = "Ignored on darwin.";
  };
}
