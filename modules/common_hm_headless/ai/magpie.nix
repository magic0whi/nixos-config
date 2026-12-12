{
  config,
  lib,
  pkgs,
  xdgRel,
  ...
}:
let
  cfg = config.services.magpie;
  jsonFormat = pkgs.formats.json { };
in
{
  options.services.magpie = {
    enable = lib.mkEnableOption "The magpie gateway" // {
      default = pkgs.stdenv.hostPlatform.isLinux; # upstream flake only packages Linux
    };
    systemd.enable = lib.mkEnableOption "The user service that runs the gateway";
    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to merge the declared `settings` into a writable `settings.json`
        during activation. Undeclared values are preserved.

        NOTE: Removing a declaration does not remove it from the file. Switching
        back to immutable settings requires backing up or removing the writable
        file.

        This does not manage the providers, keys and sign-ins in the app's other
        files; `providers.json` is always merged, since the app writes to it.
      '';
    };
    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = "JSON configuration for magpie `settings.json`";
    };
    groups = lib.mkOption {
      inherit (jsonFormat) type;
      default = [ ];
      description = ''
        Routing groups; replaces the `groups` list in `providers.json` on activation.
        Providers and keys in that file stay app-managed.
      '';
    };
  };

  config =
    let
      hasSettings = cfg.settings != { };
      # Files merged into on activation, by name under the app's config dir.
      # `providers.json` always merges: it holds the app-managed credentials.
      mutableFiles =
        lib.optionalAttrs (cfg.mutableSettings && hasSettings) {
          "settings.json" = jsonFormat.generate "magpie-settings.json" cfg.settings;
        }
        // lib.optionalAttrs (cfg.groups != [ ]) {
          "providers.json" = jsonFormat.generate "magpie-providers.json" { inherit (cfg) groups; };
        };
    in
    lib.mkIf cfg.enable {
      home = {
        persistence."/persistent".directories = [ "${xdgRel.configHome}/magpie" ];
        packages = [ pkgs.magpie-cli ];

        file = lib.mkIf (!cfg.mutableSettings && hasSettings) {
          "${xdgRel.configHome}/magpie/settings.json".source = jsonFormat.generate "magpie-settings.json" cfg.settings;
        };

        activation.magpie = lib.mkIf (mutableFiles != { }) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (
            lib.concatLines (
              lib.mapAttrsToList (
                name: staticSettings:
                lib.hm.generators.mkImpureConfigMerger {
                  inherit pkgs staticSettings;
                  jqOperation = "$dynamic * $static"; # `*` is jq's recursive object merge.
                  path = "${config.xdg.configHome}/magpie/${name}";
                  format = "json";
                  empty = "{}";
                  mode = "600";
                }
              ) mutableFiles
            )
          )
        );
      };

      systemd.user.services.magpie = lib.mkIf cfg.systemd.enable {
        Unit.Description = "magpie gateway";
        Service = {
          ExecStart = "${lib.getExe pkgs.magpie-cli} serve --web";
          Restart = "on-failure";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}
