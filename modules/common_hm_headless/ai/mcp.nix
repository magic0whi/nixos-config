{
  agent-skills,
  mySecrets,
  config,
  const,
  lib,
  mypkg,
  pkgs,
  ...
}:
let
  bearer_mcps = {
    context7 = "https://mcp.context7.com/mcp";
    deepwiki = "https://mcp.deepwiki.com/mcp";
    exa = "https://mcp.exa.ai/mcp?tools=web_search_exa,web_fetch_exa,web_search_advanced_exa";
    github = "https://api.githubcopilot.com/mcp";
    super-productivity = "http://127.0.0.1:3876/mcp";
  };
in
{
  sops.secrets =
    let
      sopsFile = mySecrets + "/services/mcp.sops.yaml";
    in
    lib.mkMerge [
      (lib.genAttrs
        (map (name: "mcp_${name}_token") (
          builtins.attrNames bearer_mcps
          ++ [
            "forgejo"
            "paperless"
          ]
        ))
        (_: {
          inherit sopsFile;
        })
      )

      {
        mcp_firecrawl_client_secret = { inherit sopsFile; };
        mcp_github_token = {
          key = "github_token";
          sopsFile = lib.mkForce (mySecrets + "/services/github.sops.yaml");
        };
      }
    ];

  programs.mcp = {
    enable = true;
    servers = lib.mkMerge [
      # Bridge bearer-authenticated Streamable HTTP MCPs over stdio via mcp-proxy
      # so Home Manager's transformMcpServer handles secret injection uniformly
      # across OpenCode, Claude Code, and Antigravity CLI.
      (builtins.mapAttrs (name: url: {
        command = toString (
          pkgs.writeShellScript "mcp-proxy-bearer" ''
            set -euo pipefail
            # log-level: default `INFO`, transport: default SSE (legacy)
            exec ${lib.getExe pkgs.mcp-proxy} \
              --log-level WARNING \
              --transport streamablehttp \
              --headers Authorization "Bearer ''${MCP_BEARER_TOKEN}" \
              "$1"
          ''
        );
        args = [ url ];
        env.MCP_BEARER_TOKEN.file = config.sops.secrets."mcp_${name}_token".path;
      }) bearer_mcps)

      {
        anki.url = "http://127.0.0.1:3141/";

        firecrawl = {
          command = toString (
            pkgs.writeShellScript "firecrawl-mcp-authelia" ''
              set -euo pipefail

              export FIRECRAWL_API_KEY="$(
                ${lib.getExe mypkg.fetch-authelia-token} \
                  --client-id firecrawl-mcp \
                  --client-secret-file ${lib.escapeShellArg config.sops.secrets.mcp_firecrawl_client_secret.path} \
                  --resource ${lib.escapeShellArg "https://firecrawl.${const.domain}"} \
                  --auth-url ${lib.escapeShellArg "https://auth.${const.domain}"}
              )"

              exec ${lib.getExe pkgs.firecrawl-mcp}
            ''
          );
          env.FIRECRAWL_API_URL = "https://firecrawl.${const.domain}";
        };

        forgejo = {
          command = "${lib.getExe pkgs.forgejo-mcp}";
          args = [
            "--transport"
            "stdio"
            "--url"
            "https://git.${const.domain}/"
          ];
          env.FORGEJO_ACCESS_TOKEN.file = config.sops.secrets.mcp_forgejo_token.path;
        };

        paperless = {
          command = lib.getExe pkgs.nodejs_24;
          args = [
            (agent-skills + "/scripts/paperless-mcp-masked.mjs")
            (lib.getExe mypkg.paperless-mcp)
          ];
          env = {
            PAPERLESS_URL = "https://paperless.${const.domain}";
            PAPERLESS_PUBLIC_URL = "https://paperless.${const.domain}";
            PAPERLESS_API_KEY.file = config.sops.secrets.mcp_paperless_token.path;
            # Restrict filesystem-mode uploads via `post_document` (colon-separated)
            PAPERLESS_MCP_UPLOAD_PATHS = lib.concatStringsSep ":" [
              "${config.home.homeDirectory}/Downloads"
              "${config.home.homeDirectory}/Documents"
              "/tmp"
            ];
          };
        };
      }
    ];
  };
}
