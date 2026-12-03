{ pkgs, ... }:
{
  home.packages = with pkgs; [
    (nvtopPackages.intel.override { nvidia = true; })
    minicom # embedded development
    chezmoi
    qpdf
    act # Run your GitHub Actions locally
    witr
    intel-undervolt

    nixpaks.wechat
  ];
  programs.obsidian.enable = true;
}
