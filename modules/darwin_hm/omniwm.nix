{
  config,
  const,
  inputs,
  lib,
  options,
  pkgs,
  ...
}:
let
  omniwmLib = inputs.omniwm-nix.lib;

  ctrl = "Control";
  mod = "Command";
  alt = "Option";
in
{
  imports = [ inputs.omniwm-nix.homeManagerModules.default ];

  programs.omniwm = {
    enable = true;
    launchd.enable = true;
    # omniwm.nix still pins 0.8.0; 0.9.0 brings per-app shortcut `passThrough`.
    package = options.programs.omniwm.package.default.overrideAttrs (
      final: _: {
        version = "0.9.0";
        src = pkgs.fetchurl {
          url = "https://github.com/OmniNull/OmniWM/releases/download/v${final.version}/OmniWM-v${final.version}.zip";
          hash = "sha256-yASw8mAXBvRs58Ue3xcy1Kjh4R0INDnNnsOZqyqCkVc=";
        };
      }
    );

    # Entries under these paths would be kept during the activation config file
    # generating.
    # preserveSettings = [
    #   "routing"
    #   "shellPermissions"
    #   "workspaceBar.iconOverrides"
    # ];

    # Merged over the packaged version's own default settings.toml, so only the
    # changed keys are listed here.
    settings = {
      general = {
        updateChecksEnabled = false;
        # OmniWM's springs are `dampingRatio 1.0, stiffness 800`; niri's focus ring uses
        # `damping-ratio 0.937 stiffness 323`. The speed multiplies stiffness by speed², so
        # 0.65 lands on 800 × 0.65² ≈ 338 — niri's settle time. Damping stays 1.0, so this
        # softens and lengthens the motion but cannot add niri's slight overshoot.
        animationSpeed = 0.65;
      };
      clipboard.historyEnabled = true;
      focus = {
        crossesMonitorAtEdge = true;
        moveCrossesMonitorAtEdge = true;
      };

      # OmniWM has no one-shot pause: it resumes on the same shortcut, on "Leave Keyboard Mode",
      # or when this timer runs out. Keep it short so one chord gets through and the WM re-arms.
      keyboardModes.pauseTimeoutSeconds = 1.0;

      gaps.size = 8.0;
      borders =
        let
          inherit (omniwmLib.colors) fromHex;
        in
        {
          width = 4.0;
          color = fromHex "#89b4fa";
          gradient = {
            enabled = true;
            direction = "topLeftToBottomRight";
            # niri fakes a rainbow with "oklch longer hue", which walks the long
            # way round the hue wheel. OmniWM lerps sRGB between two stops, so
            # nearby hues read as one flat colour; pick two far enough color to
            # show the travel.
            start = fromHex "#89b4fa";
            end = fromHex "#f5c2e7";
          };
        };

      statusBar = {
        showIcon = false; # Show OmniWM icon
        showWorkspaceName = true; # Show Workspace
        useWorkspaceId = true; # Use Workspace Number
      };
      workspaceBar.enabled = false;
      workspaces = omniwmLib.workspaces (
        lib.imap0 (i: ws_name: {
          displayName = ws_name;
          monitorAssignment.type = if i < 4 || ws_name == lib.last const.workspaces then "main" else "secondary";
        }) const.workspaces
      );

      appRules =
        let
          inherit (omniwmLib) appRule;
          to_ws =
            ws_name:
            let
              idx = lib.lists.findFirstIndex (name: name == ws_name) (-1) const.workspaces;
            in
            assert lib.assertMsg (idx >= 0) "omniwm: const.workspaces has no workspace named ${ws_name}";
            toString (idx + 1);
        in
        [
          # 1terminal
          (appRule "com.mitchellh.ghostty" { assignToWorkspace = to_ws "1terminal"; })

          # 2browser
          (appRule "org.mozilla.firefox" { assignToWorkspace = to_ws "2browser"; })
          (appRule "com.google.Chrome" { assignToWorkspace = to_ws "2browser"; })

          # 3chat - niri matches Telegram by title because its Linux app-id differs
          (appRule "ru.keepcoder.Telegram" { assignToWorkspace = to_ws "3chat"; })
          (appRule "com.tencent.xinWeChat" { assignToWorkspace = to_ws "3chat"; })
          (appRule "com.tencent.qq" { assignToWorkspace = to_ws "3chat"; })

          # 4gaming
          (appRule "com.valvesoftware.steam" { assignToWorkspace = to_ws "4gaming"; })
          (appRule "com.heroicgameslauncher.hgl" { assignToWorkspace = to_ws "4gaming"; })

          # 5music
          (appRule "org.jeffvli.feishin" { assignToWorkspace = to_ws "5music"; })

          # 6file
          (appRule "net.ankiweb.dtop" { assignToWorkspace = to_ws "6file"; })

          # 7design
          (appRule "com.super-productivity.app" { assignToWorkspace = to_ws "7design"; })

          # 8vm - the macOS counterparts of qemu and virt-manager
          (appRule "com.utmapp.UTM" { assignToWorkspace = to_ws "8vm"; })

          # 10other
        ];

      hotkeys = omniwmLib.hotkeys (
        {
          closeFocusedWindow = "${mod}+W";
          toggleContainerFullPrimarySpan = "${mod}+F";
          toggleFullscreen = "${mod}+Shift+F";
          toggleFloatingFocus = "${mod}+T";
          toggleFocusedWindowFloating = "${mod}+Shift+T";

          # Focus. niri: Mod+H/J/K/L. J/K are niri's `-window-or-workspace-` variants: they stay
          # inside the column and only change workspace at its edge. H/L's `-or-monitor-` half
          # comes from `focus.crossesMonitorAtEdge` above.
          "focus.left" = "${mod}+H";
          focusWindowOrWorkspaceDown = "${mod}+J";
          focusWindowOrWorkspaceUp = "${mod}+K";
          "focus.right" = "${mod}+L";
          focusColumnFirst = "${mod}+Home";
          focusColumnLast = "${mod}+End";

          # Move
          "move.left" = "${mod}+Shift+H";
          moveWindowDownOrToWorkspaceDown = "${mod}+Shift+J";
          moveWindowUpOrToWorkspaceUp = "${mod}+Shift+K";
          "move.right" = "${mod}+Shift+L";
          moveColumnToFirst = "${mod}+Shift+Home";
          moveColumnToLast = "${mod}+Shift+End";

          centerVisibleColumns = "${alt}+C";
          toggleColumnTabbed = "${mod}+D";
          consumeWindowIntoColumn = "${mod}+Comma";
          expelWindowFromColumn = "${mod}+Period";
          # niri's Mod+[ / Mod+] `consume-or-expel-window-*` is unassignable in OmniWM.

          # Hands the next chord to the focused app, workaround for the Cmd key
          toggleShortcutPause = "${mod}+${alt}+P";

          # Sizing
          cycleSizeForward = "${mod}+R";
          cycleSizeBackward = "${ctrl}+${mod}+R";
          cycleWindowSecondarySpanForward = "${mod}+Shift+R";
          resetWindowSecondarySpan = "${ctrl}+${mod}+Shift+R";
          "resizeContainerPrimarySpan.shrink" = "${mod}+Minus";
          "resizeContainerPrimarySpan.grow" = "${mod}+Equal";
          "resizeWindowSecondarySpan.shrink" = "${mod}+Shift+Minus";
          "resizeWindowSecondarySpan.grow" = "${mod}+Shift+Equal";
          expandContainerToAvailablePrimarySpan = "${ctrl}+${mod}+F";

          # Workspaces
          "switchWorkspace.next" = "${mod}+N";
          "switchWorkspace.previous" = "${mod}+P";
          moveColumnToWorkspaceDown = "${mod}+Shift+N";
          moveColumnToWorkspaceUp = "${mod}+Shift+P";

          "openCommandPalette.applications" = "${mod}+Space";
          "openCommandPalette.clipboard" = "${alt}+V";
          "openApp.com.mitchellh.ghostty" = "${mod}+Q";
          # Finder here, since OmniWM shortcuts cannot spawn a command.
          "openApp.com.apple.finder" = "${mod}+E";

          # AeroSpace bound `cmd-/` to cycling layouts
          toggleWorkspaceLayout = "${mod}+Slash";

          # Disable due to conflict with cycleWindowSecondarySpanForward, default
          # "Option+Shift+R"
          raiseAllFloatingWindows = "Unassigned";
          # Default keybind Control+Option+Space conflict with IME switch
          openCommandPalette = "Unassigned";
          # Conflict with OpenCode's session tab next/prev
          "focus.down" = "Unassigned";
          "focus.up" = "Unassigned";
        }
        // lib.listToAttrs (
          # Actions are 0-based workspace indices; the keys are 1 ... 9, 0 like on niri
          builtins.concatMap (
            i:
            let
              idx = toString i;
              key = toString (lib.mod (i + 1) 10);
            in
            [
              (lib.nameValuePair "switchWorkspace.${idx}" "${mod}+${key}")
              (lib.nameValuePair "moveToWorkspace.${idx}" "${mod}+Shift+${key}")
              (lib.nameValuePair "moveColumnToWorkspace.${idx}" "${ctrl}+${mod}+${key}")
            ]
          ) (lib.range 0 9)
        )
        # Disable due to conflict with moveColumnToWorkspace, default "Control+Option+${i}"
        // lib.listToAttrs (map (i: lib.nameValuePair "focusColumn.${i}" "Unassigned") (map toString (lib.range 0 8)))
      );
    };
  };

  # Browsers keep Cmd+W to close a tab instead of OmniWM closing the window.
  xdg.configFile."omniwm/init.luau".text =
    lib.concatMapStrings
      (bundleId: ''
        omniwm.rule { bundleId = "${bundleId}", passThrough = { "${mod}+W" } }
      '')
      [
        "com.google.Chrome"
        "org.mozilla.firefox"
        "com.apple.Safari"
      ];

  # OmniWM 0.9.0 reads settings.luau and converts settings.toml only while settings.luau is
  # missing. omniwm.nix still writes TOML, so drop the stale conversion whenever the TOML is
  # newer and restart OmniWM to convert it again.
  home.activation.omniwmLuauSettings = lib.hm.dag.entryAfter [ "omniwmSettings" "setupLaunchAgents" ] ''
    toml=${lib.escapeShellArg "${config.xdg.configHome}/omniwm/settings.toml"}
    luau=${lib.escapeShellArg "${config.xdg.configHome}/omniwm/settings.luau"}
    if [[ -f "$luau" && "$toml" -nt "$luau" ]]; then
      run rm -f "$luau"
      run /bin/launchctl kickstart -k "gui/$(id -u)/org.nix-community.home.omniwm" || true
    fi
  '';
}
