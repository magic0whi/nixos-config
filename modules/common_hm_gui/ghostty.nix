{
  lib,
  const,
  pkgs,
  ...
}:
{
  programs.ghostty = {
    enable = true;
    # As of Jun 1, 2025, pkgs.ghostty is still marked as broken on MacOS (aarch64-darwin)
    # TIP: Use `pkgs.emptyFile` (or `pkgs.emptyDirectory` or `null` if formers don't work) as a dummy package
    package = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.ghostty-bin else pkgs.ghostty;
    # https://ghostty.org/docs/config/reference
    settings = lib.mkMerge [
      {
        keybind = [
          "alt+left=unbind"
          "alt+right=unbind"
          "ctrl+enter=unbind" # toggle_fullscreen is annoying on NixOS
          "ctrl+tab=unbind" # Conflicts with OpenCode
          "ctrl+shift+tab=unbind"
        ];

        font-family = const.monospace.name;
        font-size = if pkgs.stdenv.hostPlatform.isDarwin then 13 else 12;

        scrollback-limit = 20 * 1024; # Units is bytes

        background-opacity = 0.93;
        background-blur = true;
      }
      # Options that only available on macOS
      (lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        macos-option-as-alt = "left";
      })
    ];
  };
}
