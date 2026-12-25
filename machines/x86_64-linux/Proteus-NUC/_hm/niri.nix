{
  lib,
  const,
  osConfig,
  pkgs,
  ...
}:
let
  # "<make> <model> <serial>" from `niri msg outputs`, must match the whole string.
  ex_mon = "IPS, Inc. (Intellectual Property Solutions, Inc.) C340SCA Unknown";
  ws_outputs = [
    "eDP-1"
    ex_mon
    ex_mon
    ex_mon
    ex_mon
    ex_mon
    ex_mon
    ex_mon
    ex_mon
    ex_mon
  ];
in
{
  wayland.windowManager.niri.extraConfig = ''
    // =============================== hardware.kdl =======================================
    // Workaround: KDL doesn't allow duplicate node in a same file
    include "${pkgs.writeText "niri-hardware.kdl" ''
      debug { render-drm-device "/dev/dri/${
        if osConfig.hardware.nvidia.sync then const.dGpuSymName else const.iGpuSymName
      }"; }
    ''}"
    // TIP: run `niri msg outputs` to find outputs
    output "${ex_mon}" {
      scale 1.25
      mode "3440x1440@164.999"
      // Outputs are sized in logical pixels. for 2560x1440 with scale 1.25, the effective width is 2560/1.25=2048
      position x=2048 y=0
      variable-refresh-rate
    }
    output "eDP-1" {
      scale 1.25
      mode "2560x1440@165.003"
      position x=0 y=0
      variable-refresh-rate
    }
  ''
  + lib.concatLines (
    lib.imap0 (i: ws: ''workspace "${ws}" { open-on-output "${builtins.elemAt ws_outputs i}"; }'') const.workspaces
  )
  + ''
    // ==================================================================================
  '';
}
