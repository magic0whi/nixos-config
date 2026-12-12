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
    enable = lib.mkEnableOption "The magpie gateway";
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
      '';
    };
    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = "JSON configuration for magpie `settings.json`";
    };
    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "@scope/opencode-foo-auth@latest" ];
      description = ''
        npm specs of the plugins to add, written to `plugins.json`. Follows
        `mutableSettings`: a read-only link when off, otherwise merged, where the
        declared list replaces the existing `plugins` array.
      '';
    };
  };

  config =
    let
      # Declared files, by name under the app's config dir.
      declaredFiles =
        lib.optionalAttrs (cfg.settings != { }) {
          "settings.json" = jsonFormat.generate "magpie-settings.json" cfg.settings;
        }
        // lib.optionalAttrs (cfg.plugins != [ ]) {
          "plugins.json" = jsonFormat.generate "magpie-plugins.json" {
            plugins = map (spec: { inherit spec; }) cfg.plugins;
          };
        };
    in
    lib.mkIf cfg.enable {
      home = {
        persistence."/persistent".directories = [ "${xdgRel.configHome}/magpie" ];
        packages = [ pkgs.magpie-cli ];

        file = lib.mkIf (!cfg.mutableSettings) (
          lib.mapAttrs' (name: source: lib.nameValuePair "${xdgRel.configHome}/magpie/${name}" { inherit source; }) declaredFiles
        );

        activation.magpie = lib.mkIf cfg.mutableSettings (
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
              ) declaredFiles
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
