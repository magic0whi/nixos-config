{
  config,
  const,
  lib,
  mypkg,
  pkgs,
  xdgRel,
  ...
}:
let
  cpaCfg = config.services.cliProxyAPI;
in
{
  home = {
    persistence."/persistent".directories = [ "${xdgRel.configHome}/Antigravity" ];
    packages = [
      # The GUI is launched from the desktop menu, so it never sees shell
      # session variables: bake the gateway settings into its launcher. The
      # hub's language_server reads the same AGY_LLM_GATEWAY_* vars as the CLI.
      (
        if cpaCfg.enable then
          (pkgs.symlinkJoin {
            name = "antigravity-hub-gateway";
            paths = [ pkgs.llm-agents.antigravity-hub ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/antigravity \
                --set AGY_LLM_GATEWAY_URL ${lib.escapeShellArg cpaCfg.url} \
                --set AGY_LLM_GATEWAY_WIRE_PROTOCOL genai \
                --set AGY_LLM_GATEWAY_MODELS ${lib.escapeShellArg (const.agyModels)}
            '';
          })
        else
          pkgs.antigravity-hub
      )
    ];
    file.".gemini/config/skills.json".text = builtins.toJSON {
      entries = [ { path = mypkg.agent-skills.outPath; } ];
    };
  };
  xdg.mimeApps.defaultApplications."x-scheme-handler/antigravity" = [ "antigravity-hub.desktop" ];
}
