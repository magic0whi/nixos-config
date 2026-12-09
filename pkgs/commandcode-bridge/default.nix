{
  lib,
  buildGoModule,
  fetchFromGitHub,
  go_1_26,
}:

let
  rev = "fcf8b30abbc06f84560e86083ac054f206c589f5";
  version = "0-unstable-2026-12-09";
in
buildGoModule.override { go = go_1_26; } {
  pname = "commandcode-bridge";
  inherit version;

  src = fetchFromGitHub {
    owner = "YogaSakti";
    repo = "CommandCode-Bridge";
    inherit rev;
    hash = "sha256-l3LBCfwBzmwvhVxLNYhyZNZy7zR65vEGg19mCrt6SFA=";
  };

  vendorHash = "sha256-ykoJVvhmyrqlBh6TKGBw8XI59D7RUrtEg0Ura4Ae9QI=";

  # The plugin is a native shared library loaded by CLIProxyAPI.
  env.CGO_ENABLED = "1";

  buildPhase = ''
    runHook preBuild
    go build -trimpath -buildmode=c-shared \
      -ldflags "-X main.Version=${version} -X main.Commit=${rev} -X main.BuildDate=1970-01-01T00:00:00Z" \
      -o commandcode-bridge.so .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 commandcode-bridge.so $out/lib/commandcode-bridge.so
    runHook postInstall
  '';

  doCheck = false;

  meta = {
    description = "CLIProxyAPI plugin for using a Command Code account through OpenAI-compatible APIs";
    homepage = "https://github.com/YogaSakti/CommandCode-Bridge";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
}
