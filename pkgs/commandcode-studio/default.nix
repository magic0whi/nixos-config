{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

let
  version = "0.3.5";
in
buildGoModule {
  pname = "commandcode-studio";
  inherit version;

  src = fetchFromGitHub {
    owner = "MyuriKanao";
    repo = "cpa-plugin-commandcode-studio";
    rev = "c27ce7a4ce0974ee5aa511ae2db177d0d97640b6";
    hash = "sha256-DBellH+qZz/ZI/DhIWsDxNhQbtM3t/ZKcIPTIYsLObA=";
  };

  vendorHash = null;

  # The plugin is a native shared library loaded by CLIProxyAPI.
  env.CGO_ENABLED = "1";

  buildPhase = ''
    runHook preBuild
    go build -trimpath -buildmode=c-shared \
      -ldflags "-s -w -X main.pluginVersion=${version} -X main.projectRepo=https://github.com/MyuriKanao/cpa-plugin-commandcode-studio" \
      -o commandcode-studio.so .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 commandcode-studio.so $out/lib/commandcode-studio.so
    runHook postInstall
  '';

  doCheck = false;

  meta = {
    description = "CLIProxyAPI plugin for Command Code accounts";
    homepage = "https://github.com/MyuriKanao/cpa-plugin-commandcode-studio";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
}
