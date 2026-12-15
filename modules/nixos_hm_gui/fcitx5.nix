{
  config,
  pkgs,
  lib,
  mylib,
  xdgRel,
  ...
}:
{
  # Rime/Pinyin learned words
  home.persistence."/persistent".directories = [ "${xdgRel.dataHome}/fcitx5" ];

  # TIP: Listing available schemas
  # for p in rime-ice rime-data; do
  #   d=$(nix build --no-link --print-out-paths nixpkgs#$p)/share/rime-data
  #   echo "== $p"
  #   for f in $d/*.schema.yaml; do
  #     printf '  %-24s %s\n' "$(basename $f .schema.yaml)" "$(rg -m1 -o '^  name: *(.*)' -r '$1' $f)"
  #   done
  # done
  xdg.dataFile =
    let
      mk_rime_cfg = name: text: {
        "fcitx5/rime/${name}" = {
          inherit text;
          # Nix store files have mtime 1, so Rime never sees them as changed and keeps the stale build.
          # Drop the compiled configs/schemas to force a rebuild on the next deploy
          onChange = ''
            rm -f "${config.xdg.dataHome}/fcitx5/rime/build/"*.yaml
            ${pkgs.systemd}/bin/busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s rime || true
          '';
        };
      };
      # Toggle 中/英 with Ctrl+F19 (sent by keyd, see nixos_gui/peripherals.nix)
      # Ctrl is required: processors run in order `ascii_composer -> recognizer
      # -> key_binder -> ...`. In ascii mode, ascii_composer returns kRejected for
      # any plain non-switch key (sending it to the app), so a bare F19 never
      # reaches key_binder. Keys with Ctrl/Alt/Super get kNoop instead ("possible
      # key binding"), letting key_binder toggle both ways.
      # Ref:
      # - https://github.com/rime/librime/blob/33e78140250125871856cdc5b42ddc6a5fcd3cd4/src/rime/gear/ascii_composer.cc#L123-L127
      # - https://github.com/rime/librime/blob/33e78140250125871856cdc5b42ddc6a5fcd3cd4/src/rime/gear/ascii_composer.cc#L129-L133
      toggle_ascii_binding."key_binder/bindings/+" = lib.singleton {
        when = "always";
        accept = "Control+F19";
        toggle = "ascii_mode";
      };
    in
    lib.mergeAttrsList [
      (mk_rime_cfg "default.custom.yaml" (
        mylib.toYAML {
          patch = mylib.evalMerge { } [
            # Schema list
            {
              # nixpkgs ships rime-ice's default.yaml as rime_ice_suggestion.yaml (see rime-ice's meta.longDescription)
              __include = "rime_ice_suggestion:/";
              schema_list = [
                { schema = "rime_ice"; } # Pinyin (雾凇拼音)
                { schema = "bopomofo"; } # Zhuyin (注音)
                { schema = "japanese"; }
              ];
            }
            # Esc (Ctrl+F19) toggles 中/英 instead of Shift
            {
              "ascii_composer/switch_key/Shift_L" = "noop";
              "ascii_composer/switch_key/Shift_R" = "noop";
            }
            toggle_ascii_binding
          ];
        }
      ))
      # Default the character-form switch [zh_hant, zh_hans, zh_hant_hk, zh_hant_tw]
      (mk_rime_cfg "bopomofo.custom.yaml" (mylib.toYAML { patch."switches/@2/reset" = 2; }))

      # Japanese's key_binder doesn't `import_preset: default`, so it misses the binding above
      (mk_rime_cfg "japanese.custom.yaml" (mylib.toYAML { patch = toggle_ascii_binding; }))

      # librime doesn't follow nested `import_tables` (non-recursive)
      (mk_rime_cfg "rime_ice_ext.dict.yaml" ''
        # Rime dictionary
        # encoding: utf-8

        ---
        ${mylib.toYAML {
          name = "rime_ice_ext";
          version = "1.0";
          sort = "by_weight";
          import_tables = [
            "cn_dicts/8105"
            "cn_dicts/base"
            "cn_dicts/ext"
            "cn_dicts/tencent"
            "cn_dicts/others"
            "zhwiki"
            "moegirl"
          ];
        }}

        ...
      '')
      (mk_rime_cfg "rime_ice.custom.yaml" (
        mylib.toYAML {
          patch = {
            "translator/dictionary" = "rime_ice_ext";
            "radical_reverse_lookup/dictionary" = "rime_ice_ext";
          };
        }
      ))
    ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.waylandFrontend = true; # Hyprland supports it
    fcitx5.addons =
      (with pkgs; [
        qt6Packages.fcitx5-configtool # Requires manually enable rime using configtool
        fcitx5-gtk # GTK IM module
      ])
      ++ lib.singleton (
        with pkgs;
        fcitx5-rime.override {
          # Files from earlier packages win on name clashes, so rime-ice's shadow rime-data's
          rimeDataPkgs = [
            rime-ice
            rime-data
            rime-japanese

            rime-moegirl
            rime-zhwiki
          ];
        }
      );
    fcitx5.settings = {
      # Toggle 中/英 with Ctrl+F19, sent by keyd when tapping the Esc key (see peripherals.nix)
      globalOptions = {
        "Hotkey/TriggerKeys"."0" = "Control+F19";
        # Switch IM groups (Default <-> Rime); the default Super+Space opens noctalia's launcher in niri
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
        GroupOrder."0" = "Rime";
        "Groups/0" = {
          Name = "Rime";
          "Default Layout" = "us";
          DefaultIM = "rime";
        };
        "Groups/0/Items/0".Name = "rime";
      };
    };
  };
}
