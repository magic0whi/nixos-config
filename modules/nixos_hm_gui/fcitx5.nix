{
  config,
  pkgs,
  lib,
  mylib,
  xdgRel,
  ...
}:
{
  home.persistence."/persistent".directories = [ "${xdgRel.configHome}/mozc" ];

  # Rime: toggle 中/英 with Ctrl+F19 (sent by keyd, see nixos_gui/peripherals.nix)
  xdg.dataFile."fcitx5/rime/default.custom.yaml" = {
    text = mylib.toYAML {
      patch = {
        "ascii_composer/switch_key/Shift_L" = "noop";
        "ascii_composer/switch_key/Shift_R" = "noop";
        # Ctrl is required: processors run in order `ascii_composer → recognizer
        # → key_binder → …`. In ascii mode, ascii_composer returns kRejected for
        # any plain non-switch key (sending it to the app), so a bare F19 never
        # reaches key_binder. Keys with Ctrl/Alt/Super get kNoop instead ("possible
        # key binding"), letting key_binder toggle both ways.
        # Ref:
        # - https://github.com/rime/librime/blob/33e78140250125871856cdc5b42ddc6a5fcd3cd4/src/rime/gear/ascii_composer.cc#L123-L127
        # - https://github.com/rime/librime/blob/33e78140250125871856cdc5b42ddc6a5fcd3cd4/src/rime/gear/ascii_composer.cc#L129-L133
        "key_binder/bindings/+" = lib.singleton {
          when = "always";
          accept = "Control+F19";
          toggle = "ascii_mode";
        };
      };
    };
    # Nix store files have mtime 1, so Rime never sees them as changed and keeps the stale build.
    # Drop the compiled configs/schemas to force a rebuild on the next deploy
    onChange = ''rm -f "${config.xdg.dataHome}/fcitx5/rime/build/"*.yaml'';
  };

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.waylandFrontend = true; # Hyprland supports it
    fcitx5.addons = with pkgs; [
      qt6Packages.fcitx5-configtool # Requires manually enable rime using configtool
      qt6Packages.fcitx5-chinese-addons
      # Chinese Traditional
      fcitx5-chewing
      fcitx5-mozc
      fcitx5-rime
      # Pinyin Dictionary
      fcitx5-pinyin-zhwiki
      fcitx5-pinyin-moegirl
      fcitx5-pinyin-minecraft

      fcitx5-gtk # GTK IM module
    ];
    fcitx5.settings = {
      # Toggle 中/英 with Ctrl+F19, sent by keyd when tapping the Esc key (see peripherals.nix)
      globalOptions = {
        "Hotkey/TriggerKeys"."0" = "Control+F19";
        # Switch IM groups (Default ↔ Rime); the default Super+Space opens noctalia's launcher in niri
        "Hotkey/EnumerateGroupForwardKeys"."0" = "Control+Alt+space";
        "Hotkey/EnumerateGroupBackwardKeys"."0" = "Control+Alt+Shift+space";
      };
      addons.classicui.globalSection = {
        "Vertical Candidate List" = false;
        PerScreenDPI = true;
        WheelForPaging = true;
        Font = "Sans 10";
        MenuFont = "Sans 10";
        TrayFont = "Sans Bold 10";
        TrayOutlineColor = "#000000";
        TrayTextColor = "#ffffff";
        PreferTextIcon = false;
        ShowLayoutNameInIcon = true;
        UseInputMethodLangaugeToDisplayText = true;
        ForceWaylandDPI = 0; # Force font DPI on Wayland
        DarkTheme = "catppuccin-mocha-pink"; # catppuccin-nix doesn't set it
      };
      inputMethod = {
        GroupOrder."0" = "Default";
        GroupOrder."1" = "Rime";
        "Groups/0" = {
          Name = "Default";
          "Default Layout" = "us";
          DefaultIM = "keyboard-us";
        };
        "Groups/0/Items/0".Name = "keyboard-us";
        "Groups/0/Items/1".Name = "pinyin";
        "Groups/0/Items/2".Name = "chewing";
        "Groups/0/Items/3".Name = "mozc";
        "Groups/1" = {
          Name = "Rime";
          "Default Layout" = "us";
          DefaultIM = "rime";
        };
        "Groups/1/Items/0".Name = "rime";
      };
    };
  };
}
