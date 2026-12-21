# Firmware missing from linux-firmware:
# - StarFive's buildroot `starfive-firmware` package (AP6256, RTL8852BU, AIC8800,
#   ECR6600U WiFi/Bluetooth)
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
          sparseCheckout = [ "package/starfive/starfive-firmware" ];
          hash = "sha256-eloVljrfppwYaaqhGWh9tbeXHIhItJYTWMyYn823hvI=";
        }
      }/package/starfive/starfive-firmware

      install -m 0644 -t $out/lib/firmware \
        "$src"/ap6256-bluetooth/BCM4345C5.hcd \
        "$src"/ap6256-sdio-wifi/fw_bcm43456c5_ag.bin \
        "$src"/ap6256-sdio-wifi/nvram_ap6256.txt \
        "$src"/rtl8852bu-bluetooth/rtl8852bu_config \
        "$src"/rtl8852bu-bluetooth/rtl8852bu_fw \
        "$src"/ECR6600U-usb-wifi/ECR6600U_transport.bin
      install -m 0644 -t $out/lib/firmware/aic8800 "$src"/aic8800-usb-wifi/aic8800/*
      install -m 0644 -t $out/lib/firmware/aic8800DC "$src"/aic8800-usb-wifi/aic8800DC/*
      install -m 0644 -t $out/lib/firmware/aic8800_sdio "$src"/aic8800-sdio-wifi/aic8800D80/*

      tar -xzf ${
        pkgs.fetchurl {
          url = "https://media.githubusercontent.com/media/starfive-tech/soft_3rdpart/1612caa97dd2ade2d51f37f10d314a7a2ac4755d/IMG_GPU/out/img-gpu-powervr-bin-1.19.6345021.tar.gz";
          hash = "sha256-ncryCEsT5ZxOUKSiiPXeVvjp7mMWJ6PoGFkWdb9hMRo=";
        }
      } --strip-components=4 -C $out/lib/firmware \
        img-gpu-powervr-bin-1.19.6345021/target/lib/firmware/rgx.fw.36.50.54.182 \
        img-gpu-powervr-bin-1.19.6345021/target/lib/firmware/rgx.sh.36.50.54.182
    '')
  ];
}
