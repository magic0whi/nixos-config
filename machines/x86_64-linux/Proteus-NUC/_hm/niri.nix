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
      name = mon: "${mon.make} ${mon.model} ${mon.serial}";
      mk_output = mon: x: ''
        output "${name mon}" {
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
    # Positions are in logical pixels: the external sits right of the internal, whose logical width is width / scale
    + mk_output internal 0
    + mk_output external (if internal.enable then builtins.floor (internal.width / internal.scale) else 0)
    # Assign all workspaces (except 0) to external monitor
    + lib.concatLines (
      lib.imap0 (
        i: ws: ''workspace "${ws}" { open-on-output "${name (if i == 0 && internal.enable then internal else external)}"; }''
      ) const.workspaces
    )
    + ''
      // ==================================================================================
    '';
}
