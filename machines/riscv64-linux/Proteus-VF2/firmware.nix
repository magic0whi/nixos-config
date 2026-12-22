{ pkgs, ... }:
{
  hardware.firmware = with pkgs; [
    starfive-firmware
    img-gpu-powervr.firmware
  ];

  # `pvrsrvkm` is built in (`DRM_IMG_ROGUE=y`) and requests its firmware at probe,
  # while still in stage 1, before the root's `/lib/firmware` is mounted
  boot.initrd.extraFirmwarePaths = [
    "rgx.fw.36.50.54.182"
    "rgx.sh.36.50.54.182"
  ];
}
