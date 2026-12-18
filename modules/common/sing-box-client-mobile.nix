{
  config,
  lib,
  mylib,
  const,
  mySecrets,
  pkgs,
  ...
}:
let
  cfg = config.services.sing-box.generateMobileConfig;
  path = "/run/sing-box/mobile";
  utils = import "${pkgs.path}/nixos/lib/utils.nix" { inherit config lib pkgs; };
in
{
  options.services.sing-box.generateMobileConfig =
    let
      settingsFormat = pkgs.formats.json { };
    in
    {
      enable = lib.mkEnableOption "Generate configs for mobile devices";
      mobile = lib.mkOption {
        type = lib.types.submodule { freeformType = settingsFormat.type; };
        readOnly = true;
        default = import (mylib.relToRoot "modules/common/_sing-box-client") {
          inherit
            config
            lib
            mylib
            const
            mySecrets
            pkgs
            ;
          isDarwin = false;
          isLinux = false;
          isMobile = true;
        };
      };
      root = lib.mkOption {
        type = lib.types.submodule { freeformType = settingsFormat.type; };
        readOnly = true;
        default = import (mylib.relToRoot "modules/common/_sing-box-client") {
          inherit
            config
            lib
            mylib
            const
            mySecrets
            pkgs
            ;
          isDarwin = false;
          isLinux = true;
          isMobile = true;
        };
      };
    };
  config = lib.mkIf cfg.enable {
    launchd.daemons.sing-box.script = ''
      # Generate alter config.json for mobile devices
      # NOTE: sing-box will treat all the *.json in the working directory as splitted config
      ${pkgs.writeShellScript "sing-box-gen-mobile-config" ''
        set -euo pipefail
        mkdir -p ${path}
        ${utils.genJqSecretsReplacementSnippet cfg.mobile "${path}/mobile.json"}
        chown --reference=/run/sing-box ${path}/mobile.json
      ''}

      # Generate alter config.json for rooted mobile devices
      ${pkgs.writeShellScript "sing-box-gen-root-mobile-config" ''
        set -euo pipefail
        mkdir -p ${path}
        ${utils.genJqSecretsReplacementSnippet cfg.root "${path}/root.json"}
        chown --reference=/run/sing-box ${path}/root.json
      ''}
    '';

    systemd.services.sing-box.serviceConfig.ExecStartPre = [
      # Generate alter config.json for mobile devices
      # NOTE: sing-box will treat all the *.json in the working directory as splitted config
      "+-${pkgs.writeShellScript "sing-box-gen-mobile-config" ''
        set -euo pipefail
        mkdir -p ${path}
        ${utils.genJqSecretsReplacementSnippet cfg.mobile "${path}/mobile.json"}
        chown --reference=/run/sing-box ${path}/mobile.json
      ''}"
      # Generate alter config.json for rooted mobile devices
      "+-${pkgs.writeShellScript "sing-box-gen-root-mobile-config" ''
        set -euo pipefail
        mkdir -p ${path}
        ${utils.genJqSecretsReplacementSnippet cfg.root "${path}/root.json"}
        chown --reference=/run/sing-box ${path}/root.json
      ''}"
    ];
  };
}
