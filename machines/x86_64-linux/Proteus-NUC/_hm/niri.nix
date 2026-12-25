{
  lib,
  const,
  osConfig,
  pkgs,
  ...
}:
{
  wayland.windowManager.niri.extraConfig =
    let
      inherit (const.monitors) internal external;
      # niri matches "<make> <model> <serial>" as a whole (case-insensitive)
      mk_mon_name = mon: "${mon.make} ${mon.model} ${mon.serial}";
      mk_output = mon: x: ''
        output "${mk_mon_name mon}" {
          ${lib.optionalString (!mon.enable) "off"}
          scale ${builtins.toJSON mon.scale}
          mode "${toString mon.width}x${toString mon.height}@${mon.refresh}"
          position x=${toString x} y=0
          ${lib.optionalString mon.vrr "variable-refresh-rate"}
        }
      '';
    in
    ''
      // =============================== hardware.kdl =======================================
      // Workaround: KDL doesn't allow duplicate node in a same file
      include "${pkgs.writeText "niri-hardware.kdl" ''
        debug { render-drm-device "/dev/dri/${
          if osConfig.hardware.nvidia.sync then const.dGpuSymName else const.iGpuSymName
        }"; }
      ''}"
      // TIP: run `niri msg outputs` to find outputs
    ''
    # The external monitor sits right of the internal
    + mk_output internal 0
    + mk_output external (if internal.enable then builtins.floor (internal.width / internal.scale) else 0)
    + lib.concatLines (
      map (
        ws:
        ''workspace "${ws}" { open-on-output "${
          mk_mon_name (if ws == lib.last const.workspaces && internal.enable then internal else external)
        }"; }''
      ) const.workspaces
    )
    + ''
      // ==================================================================================
    '';
}
