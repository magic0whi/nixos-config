{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.traefik;

  format = pkgs.formats.toml { };

  dynamicConfigFile =
    if cfg.dynamicConfigFile == null then
      format.generate "traefik-dynamic.toml" cfg.dynamicConfigOptions
    else
      cfg.dynamicConfigFile;

  staticConfigFile =
    if cfg.staticConfigFile == null then
      format.generate "traefik-static.toml" (
        lib.recursiveUpdate cfg.staticConfigOptions {
          providers.file = {
            filename = "${dynamicConfigFile}";
            # The file provider watches the parent directory of `filename`
            # recursively. Because the generated config lives in /nix/store,
            # watching would make Traefik open every store file, exhaust its
            # file descriptor limit, and pin the whole store as open-fd GC roots.
            # The store path changes on rebuild, which restarts the daemon, so
            # watching is not needed.
            watch = false;
          };
        }
      )
    else
      cfg.staticConfigFile;

  runtimeDir = "/var/run/traefik";
  finalStaticConfigFile = if cfg.environmentFiles == [ ] then staticConfigFile else "${runtimeDir}/config.toml";
in
{
  options.services.traefik = {
    enable = lib.mkEnableOption "Traefik web server";

    package = lib.mkPackageOption pkgs "traefik" { };

    staticConfigFile = lib.mkOption {
      default = null;
      example = lib.literalExpression "/path/to/static_config.toml";
      type = lib.types.nullOr lib.types.path;
      description = ''
        Path to traefik's static configuration to use.
        (Using that option has precedence over `staticConfigOptions` and `dynamicConfigOptions`)
      '';
    };

    staticConfigOptions = lib.mkOption {
      description = ''
        Static configuration for Traefik.
      '';
      type = format.type;
      default = {
        entryPoints.http.address = ":80";
      };
      example = {
        entryPoints.web.address = ":8080";
        entryPoints.http.address = ":80";

        api = { };
      };
    };

    dynamicConfigFile = lib.mkOption {
      default = null;
      example = lib.literalExpression "/path/to/dynamic_config.toml";
      type = lib.types.nullOr lib.types.path;
      description = ''
        Path to traefik's dynamic configuration to use.
        (Using that option has precedence over `dynamicConfigOptions`)
      '';
    };

    dynamicConfigOptions = lib.mkOption {
      description = ''
        Dynamic configuration for Traefik.
      '';
      type = format.type;
      default = { };
      example = {
        http.routers.router1 = {
          rule = "Host(`localhost`)";
          service = "service1";
        };

        http.services.service1.loadBalancer.servers = [ { url = "http://localhost:8080"; } ];
      };
    };

    dataDir = lib.mkOption {
      default = "/Library/Application Support/traefik";
      type = lib.types.path;
      description = ''
        Location for any persistent data traefik creates, ie. acme
      '';
    };

    environmentFiles = lib.mkOption {
      default = [ ];
      type = lib.types.listOf lib.types.path;
      example = [ "/run/secrets/traefik.env" ];
      description = ''
        Files to load as environment file. Environment variables from this file
        will be substituted into the static configuration file using envsubst.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    system.activationScripts.postActivation.text = ''
      if [ ! -d ${lib.escapeShellArg cfg.dataDir} ]; then
        echo "Setting up Traefik directory..."
        install -dm700 ${lib.escapeShellArg cfg.dataDir}
      fi
    '';

    launchd.daemons.traefik = {
      script = ''
        set -euo pipefail
        ${lib.optionalString (cfg.environmentFiles != [ ]) ''
          # Emulate systemd EnvironmentFile parsing
          load_env_file() {
            local file=$1
            if [ ! -f "$file" ]; then return 2; fi

            while IFS= read -r line || [ -n "$line" ]; do
              [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*# ]] && continue

              local key="''${line%%=*}"
              local value="''${line#*=}"

              if [[ "$value" == \"*\" ]] || [[ "$value" == \'*\' ]]; then
                value="''${value:1:-1}"
              fi

              export "$key"="$value"
            done < "$file"
          }
          ${lib.concatMapStringsSep "\n" (f: "load_env_file ${lib.escapeShellArg f}") cfg.environmentFiles}
          mkdir -p ${lib.escapeShellArg runtimeDir}
          chmod 0700 ${lib.escapeShellArg runtimeDir}
          ${pkgs.envsubst}/bin/envsubst -i ${lib.escapeShellArg staticConfigFile} -o ${lib.escapeShellArg finalStaticConfigFile}
        ''}
        exec ${cfg.package}/bin/traefik --configfile=${lib.escapeShellArg finalStaticConfigFile}
      '';
      serviceConfig = {
        Label = "org.nixos.traefik";
        RunAtLoad = true;
        KeepAlive = {
          Crashed = true;
          SuccessfulExit = false;
        };
        WorkingDirectory = cfg.dataDir;
        StandardOutPath = "/Library/Logs/org.nixos.traefik.stdout.log";
        StandardErrorPath = "/Library/Logs/org.nixos.traefik.stderr.log";
      };
    };
  };
}
