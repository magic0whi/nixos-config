{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  # fcitx5 is Linux-only
  config = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    # Native Steel module (cdylib)
    # Ref: https://codeberg.org/maxschipper/helix-plugins-nix/src/commit/31001111b14134330a2315378a024daaa95c66f7/README.md#adding-plugins-that-are-not-packaged-here
    programs.helix.plugins.helix-fcitx-focus = pkgs.helixPlugins.buildHelixPluginWithNative {
      pname = "helix-fcitx-focus";
      version = "0.1.0";
      src = inputs.helix-fcitx-focus;
      cargoLock = {
        lockFile = inputs.helix-fcitx-focus + "/Cargo.lock";
        # `steel-core` is a git dependency
        allowBuiltinFetchGit = true;
      };
      doCheck = false;
      passthru.cogName = "helix-fcitx-focus"; # default `args.pname`, used to determine where to install the plugin to
    };

    xdg.configFile."helix/init.scm".text = ''
      (require "helix-fcitx-focus/cogs/fcitx-focus.scm")
    '';
  };
}
