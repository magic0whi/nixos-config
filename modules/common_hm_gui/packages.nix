{
  lib,
  pkgs,
  xdgRel,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
in
{
  networking.firewall =
    let
      localsend_port = 53317;
    in
    {
      allowedTCPPorts = [ localsend_port ];
      allowedUDPPorts = [ localsend_port ];
    };
  home.packages =
    (with pkgs; [
      feishin
      localsend # Alternative to AirDrop
      libnotify # notify-send

      moonlight-qt # Remote desktop client

      ## Games
      # modrinth-app
      # r2modman
      # prismlauncher # A free, open source launcher for Minecraft
      # winetricks # A script to install DLLs needed to work around problems in Wine

      ## Creative
      # kicad # Consumes a lot of storage, as of 7/24/2025, it's broken on macOS
      # kicad-small # 3D printing, eletrical engineering (without 3D models)
      code-cursor # An AI code editor
      musescore # Music notation
      # reaper # Audio production

      ## 2D game design
      # aseprite # Animated sprite editor & pixel art tool

      # Dev-tools
      # insomnia # REST client
      # wireshark # Network analyzer

      # Video/audio tools
      # cava # For visualizing audio
    ])
    ++ lib.optionals (!isDarwin) (
      with pkgs;
      [
        blender # 3D modeling, currently broken on darwin

        # Vector graphics
        (inkscape-with-extensions.override {
          inkscapeExtensions = with inkscape-extensions; [
            # TODO: Drop once https://github.com/NixOS/nixpkgs/pull/608737 reaches the pinned nixpkgs. TexText installs
            # no dist-info, so pythonMetadataCheckPhase fails
            (textext.overrideAttrs { dontCheckPythonMetadata = true; })
          ];
        })

        super-productivity
      ]
    )
    ++ [ (if isDarwin then pkgs.libreoffice-bin else pkgs.libreoffice) ];
  home.persistence."/persistent".directories = [
    "${xdgRel.configHome}/blender"
    "${xdgRel.configHome}/feishin"
    "${xdgRel.configHome}/libreoffice"
    "${xdgRel.configHome}/superProductivity"
    "${xdgRel.dataHome}/org.localsend.localsend_app"
  ];
  programs.discord.enable = true; # Update too frequently, it is recommend to use the web version instead
}
