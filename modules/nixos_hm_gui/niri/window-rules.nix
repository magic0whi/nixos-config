# TIP: `niri msg pick-window`
{ const, lib, ... }:
let
  wsAt = builtins.elemAt const.workspaces;
  super_rules = [
    # LaTeX viewer
    {
      action = "open-focused false";
      matches = [ ''match app-id=r#"^org\.pwmt\.zathura$"#'' ];
    }

    # Windows that better float
    {
      action = "open-floating true";
      matches = [
        ''match app-id="yad"''
        ''match app-id=r#"^org\.inkscape\.Inkscape$"# title="Function Plotter"''
        ''match title="Select what to share"'' # Screensharing (xdg-desktop-portal-hyprland)
        ''match app-id=r#"^org\.keepassxc\.KeePassXC$"# title="KeePassXC - Passkey credentials"''
        # libsecret prompt
        ''match app-id=r#"^org\.keepassxc\.KeePassXC$"# title=r#"^KeePassXC - +Access Request$"#''
        ''match app-id=r#"^(com\.gabm\.)?satty$"#'' # Screenshot annotation (nirishot)
        ''match app-id="wechat" title="Photos and Videos"'' # Media preview
        # thinkorswim dialogs (Java app shares `java-lang-Thread` app-id)
        ''match app-id=r#"^java-lang-Thread$"# title="^Logon to thinkorswim$"''
        ''match app-id=r#"^java-lang-Thread$"# title=r#"^Chat Main@thinkorswim"#''
      ];
    }

    # Terminal applications - open in workspace 1, with blur
    {
      action = ''open-on-workspace "${wsAt 1}"'';
      matches = [
        ''
          // Ghostty 1.4 has native blur via ext-background-effect
          match app-id="com.mitchellh.ghostty"
        ''
      ];
    }
    # Web browsers - open in workspace 2
    {
      action = ''
        open-on-workspace "${wsAt 2}"
        // open-maximized true
      '';
      matches = [
        ''match app-id="firefox"''
        ''match app-id="google-chrome"''
      ];
    }
    # Video Picture-in-Picture, placed after the web browser rule to override its open-maximized
    {
      action = ''
        open-floating true
        open-maximized false
        default-floating-position x=5 y=5 relative-to="bottom-right"
        default-column-width { fixed 480; }
        default-window-height { fixed 270; }
      '';
      matches = [
        ''match app-id="^firefox$" title="^Picture-in-Picture$"''
        ''match title="^Picture in picture$"''
        ''
          // Chrome titles PiP with the page title, without the " - Google Chrome" suffix
          match app-id="^google-chrome$"
          exclude title=" - Google Chrome$"
        ''
      ];
    }
    # Chat applications - open in workspace 3
    {
      action = ''open-on-workspace "${wsAt 3}"'';
      matches = [
        ''
          // match app-id="org.telegram.desktop"
          match title="^Telegram"
        ''
        ''match app-id="wechat" ''
        ''match app-id="QQ"''
      ];
    }
    # Gaming applications - open in workspace 4
    {
      action = ''open-on-workspace "${wsAt 4}"'';
      matches = [
        ''match app-id="steam"''
        ''match app-id="steam_app_default"''
        ''match app-id="heroic"''
        ''match app-id="net.lutris.Lutris"''
        ''match app-id="com.vysp3r.ProtonPlus"''
        ''match app-id="^moe.launcher" // Run anime games on Linux''
        ''match app-id=".exe$" // All *.exe (Windows applications)''
      ];
    }
    # Music applications - open in workspace 5
    {
      action = ''open-on-workspace "${wsAt 5}"'';
      matches = [ ''match app-id="feishin"'' ];
    }
    # File management applications - open in workspace 6
    {
      action = ''open-on-workspace "6file"'';
      matches = [
        ''match app-id="com.github.johnfactotum.Foliate"''
        ''match app-id="thunar"''
        ''match app-id="anki"''
      ];
    }
    {
      action = ''open-on-workspace "${wsAt 7}"'';
      matches = [ ''match app-id="superproductivity"'' ];
    }
    # VM - open in workspace 8vm
    {
      action = ''open-on-workspace "8vm"'';
      matches = [
        ''match app-id="qemu"''
        ''match app-id=".virt-manager-wrapped"''
      ];
    }
    # Other applications - open in workspace 0
    {
      action = ''open-on-workspace "0other"'';
      matches = [
        ''match app-id="Clash-verge"''
        ''
          match app-id="Zoom Workplace"
          match title="^(Zoom Workplace)( - Free account)?$" // Zoom Home Page
        ''
      ];
    }
    # Zoom - other windows (requires floating)
    {
      action = ''
        open-on-workspace "0other"
        open-floating true
      '';
      matches = lib.singleton ''
        match app-id="Zoom Workplace"
        exclude title="^(Zoom Workplace)( - Free account)?$"
      '';
    }
    # Notifications shows bottom right
    {
      action = ''
        open-floating true
        open-focused false
        default-floating-position x=0 y=0 relative-to="bottom-right"
      '';
      matches = lib.singleton ''match app-id="^$" // match exactly empty string, avoid to be the default behavior'';
    }
  ];
in
{
  wayland.windowManager.niri.extraConfig = ''
    // =========================== window-rules.kdl =================================
    // https://niri-wm.github.io/niri/Configuration%3A-Window-Rules.html
  ''
  + lib.concatLines (
    builtins.concatMap (
      rules:
      map (match: ''
        window-rule {
          ${match}
          ${rules.action}
        }
      '') rules.matches
    ) super_rules
  )
  + ''
    // ==================================================================================
  '';
}
