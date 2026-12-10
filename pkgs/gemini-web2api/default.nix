{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "gemini-web2api";
  version = "1.0.12";

  src = fetchFromGitHub {
    owner = "jianli9158";
    repo = "cpa-plugin-gemini-web2api";
    rev = "c37a6acd2fb8d4c59f9d4b4fba2f8e603a7e1492";
    hash = "sha256-zy1fyDljDA/RDRDmAdiAIRXYlLV9Av4O51pqJvEiGbg=";
  };

  vendorHash = "sha256-EaOrFQmyUIOYkSUdnqLZ9OZWZpMRTbs706HRodAuSTw=";

  # The plugin is a native shared library loaded by CLIProxyAPI.
  env.CGO_ENABLED = "1";

  buildPhase = ''
    runHook preBuild
    go build -trimpath -ldflags="-s -w" -buildmode=c-shared \
      -o gemini-web2api.so ./cmd/gemini-web2api-plugin
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 gemini-web2api.so $out/lib/gemini-web2api.so
    runHook postInstall
  '';

  doCheck = false;

  meta = {
    description = "Gemini Web API plugin for CLIProxyAPI";
    homepage = "https://github.com/jianli9158/cpa-plugin-gemini-web2api";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
}
