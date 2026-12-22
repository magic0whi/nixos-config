# Firmware missing from linux-firmware:
# - StarFive's buildroot `starfive-firmware` package (AP6256, RTL8852BU, AIC8800,
#   ECR6600U WiFi/Bluetooth)
# - Wave511 VPU decoder firmware for the in-tree `wave5` driver
# - PowerVR Rogue GPU firmware for the vendor kernel's `pvrsrvkm` driver
{ pkgs, ... }:
{
  hardware.firmware = [
    (pkgs.runCommand "starfive-firmware" { } ''
      mkdir -p $out/lib/firmware/aic8800 $out/lib/firmware/aic8800DC $out/lib/firmware/aic8800_sdio
      src=${
        pkgs.fetchgit {
          url = "https://github.com/starfive-tech/buildroot.git";
          rev = "70e7c10de57195237ee4ae95f3c87637a39429b0";
          sparseCheckout = [
            "package/starfive/starfive-firmware"
            "package/starfive/wave511"
          ];
          hash = "sha256-0XH9NkwzArhI7JYOPmtPt8Gb/FXEspRVyOFAMbTrON0=";
        }
      }/package/starfive

      install -m 0644 -t $out/lib/firmware \
        "$src"/starfive-firmware/ap6256-bluetooth/BCM4345C5.hcd \
        "$src"/starfive-firmware/ap6256-sdio-wifi/fw_bcm43456c5_ag.bin \
        "$src"/starfive-firmware/ap6256-sdio-wifi/nvram_ap6256.txt \
        "$src"/starfive-firmware/rtl8852bu-bluetooth/rtl8852bu_config \
        "$src"/starfive-firmware/rtl8852bu-bluetooth/rtl8852bu_fw \
        "$src"/starfive-firmware/ECR6600U-usb-wifi/ECR6600U_transport.bin \
        "$src"/wave511/wave511_dec_fw.bin
      install -m 0644 -t $out/lib/firmware/aic8800 "$src"/starfive-firmware/aic8800-usb-wifi/aic8800/*
      install -m 0644 -t $out/lib/firmware/aic8800DC "$src"/starfive-firmware/aic8800-usb-wifi/aic8800DC/*
      install -m 0644 -t $out/lib/firmware/aic8800_sdio "$src"/starfive-firmware/aic8800-sdio-wifi/aic8800D80/*
    '')
    pkgs.img-gpu-powervr.firmware
  ];

  # `pvrsrvkm` is built in (`DRM_IMG_ROGUE=y`) and requests its firmware at probe,
  # while still in stage 1, before the root's `/lib/firmware` is mounted
  boot.initrd.extraFirmwarePaths = [
    "rgx.fw.36.50.54.182"
    "rgx.sh.36.50.54.182"
  ];
}
