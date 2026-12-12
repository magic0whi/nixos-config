{
  const,
  pkgs,
  xdgRel,
  ...
}:
{
  ## BEGIN vscode.nix
  home.persistence."/persistent".directories = [
    # VSCode
    ".vscode"
    "${xdgRel.configHome}/Code/User"
  ];
  programs.vscode = {
    enable = true;
    package =
      if (!pkgs.stdenv.hostPlatform.isDarwin) then
        # gnome-libsecret works on KeePassXC's secret service
        pkgs.vscode.override { commandLineArgs = [ "--password-store=gnome-libsecret" ]; }
      else
        pkgs.vscode;
    # Let vscode sync and update its configuration & extensions across devices, using github account
    profiles.default = {
      userSettings = {
        "editor.wordWrap" = "on";
        "editor.rulers" = with const.lineWidth; [
          soft
          hard
        ];
      };
      extensions = with pkgs.vscode-extensions; [ myriad-dreamin.tinymist ];
    };
  };
  # programs.joplin-desktop.enable = true; # Note taking app, https://joplinapp.org/help/
  ## END vscode.nix
}
