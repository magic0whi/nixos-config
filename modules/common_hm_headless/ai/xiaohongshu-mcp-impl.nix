{
  config,
  lib,
  mypkg,
  pkgs,
  xdgRel,
  ...
}:
{
  options.services.xiaohongshu-mcp = {
    enable = lib.mkEnableOption "The xiaohongshu-mcp server";
    package = lib.mkOption {
      type = lib.types.package;
      default = mypkg.xiaohongshu-mcp;
      defaultText = lib.literalExpression "mypkg.xiaohongshu-mcp";
      description = "The xiaohongshu-mcp package to use.";
    };
    listen = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the xiaohongshu-mcp server listens on.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 18060;
      description = "Port the xiaohongshu-mcp server listens on.";
    };
  };

  config =
    let
      cfg = config.services.xiaohongshu-mcp;
      listenAddr = "${cfg.listen}:${toString cfg.port}";
    in
    lib.mkIf cfg.enable {
      home.persistence."/persistent".directories = [
        "${xdgRel.stateHome}/xiaohongshu-mcp" # Cookies and the pinned browser fingerprint
        "${xdgRel.cacheHome}/xiaohongshu-mcp" # ~180MB Chromium build fetched on first start
      ];

      # Upstream listens on all interfaces by default; bind to the configured address explicitly.
      systemd.user.services.xiaohongshu-mcp = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        Unit.Description = "xiaohongshu-mcp server";
        Service = {
          ExecStart = "${lib.getExe cfg.package} -port ${listenAddr}";
          Environment = [ "COOKIES_PATH=%S/xiaohongshu-mcp/cookies.json" ];
          Restart = "on-failure";
        };
        Install.WantedBy = [ "default.target" ];
      };

      launchd.agents.xiaohongshu-mcp = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        enable = true;
        config = {
          ProgramArguments = [
            (lib.getExe cfg.package)
            "-port"
            listenAddr
          ];
          EnvironmentVariables.COOKIES_PATH = "${config.xdg.stateHome}/xiaohongshu-mcp/cookies.json";
          RunAtLoad = true;
          KeepAlive.SuccessfulExit = false; # Restart on failure, like `Restart=on-failure`
          StandardOutPath = "${config.home.homeDirectory}/Library/Logs/xiaohongshu-mcp/stdout.log";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/xiaohongshu-mcp/stderr.log";
        };
      };
    };
}
