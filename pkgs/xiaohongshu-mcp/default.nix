{
  lib,
  stdenv,
  buildGoModule,
  buildFHSEnv,
  fetchFromGitHub,
  symlinkJoin,
}:
let
  unwrapped = buildGoModule rec {
    pname = "xiaohongshu-mcp";
    version = "0-unstable-2026-12-13";

    src = fetchFromGitHub {
      owner = "xpzouying";
      repo = "xiaohongshu-mcp";
      rev = "9aa836622fd496c74d2fe04c38c0a8be082e59f5";
      hash = "sha256-mCB5UTq5avt0ui+C9cbeq20cA9VoQhARHLKNBzBY+AQ=";
    };

    vendorHash = "sha256-1/Chbx/E7n19z95XT4mBLujDziFGk+3f7RMAY8ps6JI=";

    # FIX: Upstream pins a patch release newer than the Go in nixpkgs
    postPatch = ''
      substituteInPlace go.mod --replace-fail 'go 1.27.5' 'go 1.27.4'
    '';

    subPackages = [
      "."
      "cmd/login"
    ];

    env.CGO_ENABLED = 0;
    ldflags = [
      "-s"
      "-w"
      "-X main.version=${version}"
    ];

    doCheck = false; # Tests launch a browser and hit xiaohongshu.com

    postInstall = ''
      mv $out/bin/login $out/bin/xiaohongshu-login
    '';

    meta = {
      description = "MCP server for xiaohongshu.com";
      homepage = "https://github.com/xpzouying/xiaohongshu-mcp";
      license = lib.licenses.asl20;
      mainProgram = "xiaohongshu-mcp";
    };
  };

  # The server downloads its own fingerprint-patched Chromium build into
  # `$XDG_CACHE_HOME/xiaohongshu-mcp/browser/` on first run and refuses any
  # other browser, so on Linux run it inside an FHS env with Chromium's
  # runtime libraries (the browser inherits the env as a child process).
  fhs =
    name:
    buildFHSEnv {
      inherit name;
      runScript = "${unwrapped}/bin/${name}";
      targetPkgs =
        pkgs: with pkgs; [
          alsa-lib
          at-spi2-atk
          at-spi2-core
          atk
          cairo
          cups
          dbus
          expat
          fontconfig
          freetype
          gdk-pixbuf
          glib
          gtk3
          libdrm
          libgbm
          libGL
          libx11
          libxcb
          libxcomposite
          libxcursor
          libxdamage
          libxext
          libxfixes
          libxi
          libxkbcommon
          libxrandr
          libxrender
          libxscrnsaver
          libxshmfence
          libxtst
          mesa
          noto-fonts-cjk-sans
          nspr
          nss
          pango
          systemd
          vulkan-loader
          zlib
        ];
    };
in
if stdenv.hostPlatform.isLinux then
  symlinkJoin {
    name = "xiaohongshu-mcp-${unwrapped.version}";
    paths = [
      (fhs "xiaohongshu-mcp")
      (fhs "xiaohongshu-login")
    ];
    passthru = { inherit unwrapped; };
    inherit (unwrapped) meta;
  }
else
  unwrapped
