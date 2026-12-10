{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "opencode-go-oauth";
  version = "0.1.14";

  src = fetchFromGitHub {
    owner = "esauvisky";
    repo = "CLIProxyAPI-OpenCode-Go-Plugin";
    rev = "4ee7a71036f5c829651b2e5b0ff04ef75a6665e2";
    hash = "sha256-3/TUpgbA8eqAku6N/3EQ/wTq8psbbtpwctK4S1TiKtk=";
  };

  proxyVendor = true;
  vendorHash = "sha256-rj7QJmRn3HADT7/9wLOo206HlbwDWffFAUe4z53qVjw=";

  # The plugin's go.mod expects CLIProxyAPI checked out as a sibling. Use the
  # tidied module files (upstream tidies against a newer CLIProxyAPI) and point
  # the replace directive at the same version the gateway is built against.
  postPatch = ''
    cp ${./go.mod} go.mod
    cp ${./go.sum} go.sum
    substituteInPlace go.mod --replace-fail '../CLIProxyAPI' '${
      fetchFromGitHub {
        owner = "router-for-me";
        repo = "CLIProxyAPI";
        tag = "v8.1.18";
        hash = "sha256-tJIN9I/qp3fmArPXpUT+ByvM1dP4X5kVJZ88310rrE0=";
      }
    }'
  '';

  # The plugin is a native shared library loaded by CLIProxyAPI.
  env.CGO_ENABLED = "1";

  buildPhase = ''
    runHook preBuild
    go build -trimpath -buildvcs=false -buildmode=c-shared \
      -o opencode-go-oauth.so .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 opencode-go-oauth.so $out/lib/opencode-go-oauth.so
    runHook postInstall
  '';

  doCheck = false;

  meta = {
    description = "OpenCode Go OAuth provider plugin for CLIProxyAPI";
    homepage = "https://github.com/esauvisky/CLIProxyAPI-OpenCode-Go-Plugin";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
}
