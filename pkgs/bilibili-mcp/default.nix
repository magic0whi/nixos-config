{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  python3,
  ffmpeg,
}:
stdenvNoCC.mkDerivation {
  pname = "bilibili-mcp";
  version = "0-unstable-2026-03-10";

  src = fetchFromGitHub {
    owner = "adoresever";
    repo = "bilibili-mcp";
    rev = "1521d19d4118bfe23e08ec4c7702991c5f9de0ba";
    hash = "sha256-sEw7mg2rlJrv+ZWwwz2cUPah2o5vAaLi/O6Z3T9+rio=";
  };

  nativeBuildInputs = [ makeWrapper ];

  # - `mcp` 2.x renamed `FastMCP` to `MCPServer`, keeping the `@tool()` / `run()`
  #   API the script uses.
  # - Upstream keeps the login credential and QR code next to the script, which
  #   is read-only in the store. Move them to `$BILIBILI_MCP_STATE_DIR`.
  postPatch = ''
    substituteInPlace mcp_server.py \
      --replace-fail 'from mcp.server.fastmcp import FastMCP' 'from mcp.server.mcpserver import MCPServer as FastMCP' \
      --replace-fail 'Path(__file__).parent' '_STATE_DIR' \
      --replace-fail 'from pathlib import Path' "$(
        printf '%s\n' \
          'from pathlib import Path' \
          '_STATE_DIR = Path(os.environ.get("BILIBILI_MCP_STATE_DIR") or Path.home() / ".local/state/bilibili-mcp")' \
          '_STATE_DIR.mkdir(parents=True, exist_ok=True)'
      )"
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 mcp_server.py $out/share/bilibili-mcp/mcp_server.py
    makeWrapper ${
      lib.getExe (
        python3.withPackages (ps: [
          ps.aiohttp
          ps.mcp
          # nixpkgs dropped it when the GitHub source vanished; PyPI still has the sdist
          (ps.buildPythonPackage rec {
            pname = "bilibili-api-python";
            version = "17.4.2";
            pyproject = true;

            src = ps.fetchPypi {
              pname = "bilibili_api_python";
              inherit version;
              hash = "sha256-PsYuqkVwJ3mVfq9w+6DF/3yFgFSATLYFeA92/uOI69U=";
            };

            build-system = [
              ps.setuptools
              ps.setuptools-scm
            ];

            dependencies = with ps; [
              apscheduler
              beautifulsoup4
              brotli
              colorama
              lxml
              pillow
              pycryptodomex
              pyjwt
              pyyaml
              qrcode
              qrcode-terminal
              yarl
            ];

            # Tests call the live Bilibili API
            doCheck = false;
            pythonImportsCheck = [ "bilibili_api" ];

            meta.license = lib.licenses.gpl3Plus;
          })
        ])
      )
    } $out/bin/bilibili-mcp \
      --add-flags $out/share/bilibili-mcp/mcp_server.py \
      --prefix PATH : ${lib.makeBinPath [ ffmpeg ]}
    runHook postInstall
  '';

  meta = {
    description = "MCP server for Bilibili";
    homepage = "https://github.com/adoresever/bilibili-mcp";
    license = lib.licenses.mit;
    mainProgram = "bilibili-mcp";
  };
}
