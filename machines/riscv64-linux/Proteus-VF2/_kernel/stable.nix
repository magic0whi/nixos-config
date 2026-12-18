# Upstream 6.12.y stable updates on top of the vendor tree (6.12.5), applied as
# kernel.org's incremental patches. Where a release conflicts with StarFive's changes,
# those files are dropped from that release's patch and replaced by a hand-merged
# `stable/6.12.N.patch`, or left as StarFive's when the vendor tree already has the
# fix. A later release touching the same files still fails loudly.
#
# To bump: add the new release's hash below and rebuild; on conflict, add the files to
# `conflicts` with a merged patch.
{ lib, pkgs }:
let
  hashes = import ./stable-hashes.nix;
  conflicts = {
    "19" = [ "drivers/gpu/drm/drm_fbdev_ttm.c" ];
    "31" = [ "drivers/usb/host/xhci-mem.c" ];
    # StarFive already backported this fix
    "32" = [ "drivers/phy/starfive/phy-jh7110-usb.c" ];
    # StarFive already has the jh7110s entry; its imx219 uses per-mode crops, not binning
    "64" = [
      "drivers/cpufreq/cpufreq-dt-platdev.c"
      "drivers/media/i2c/imx219.c"
    ];
    "90" = [ "drivers/spi/spi-pl022.c" ];
    "103" = [ "drivers/media/i2c/imx219.c" ];
    "111" = [
      "drivers/usb/host/xhci-mem.c"
      "include/linux/workqueue.h"
    ];
    "114" = [ "drivers/tty/serial/8250/8250_core.c" ];
    "117" = [ "drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c" ];
    "119" = [ "sound/soc/dwc/dwc-i2s.c" ];
    # Splits the PWM controller into per-channel nodes, which StarFive's pwm-ocores
    # (one node, channels at offsets from one base) and its EVB DTs (`&pwm`) don't
    # support; keep StarFive's DTs
    "120" = map (f: "arch/riscv/boot/dts/starfive/${f}") [
      "jh7100-common.dtsi"
      "jh7100.dtsi"
      "jh7110-common.dtsi"
      "jh7110-milkv-mars.dts"
      "jh7110-pine64-star64.dts"
      "jh7110-starfive-visionfive-2.dtsi"
      "jh7110.dtsi"
    ];
  };
in
lib.concatMap (
  n:
  let
    v = toString n;
    incr = pkgs.fetchurl {
      url = "https://cdn.kernel.org/pub/linux/kernel/v6.x/incr/patch-6.12.${toString (n - 1)}-${v}.xz";
      hash = hashes.${v};
    };
    hand_fix = ./stable + "/6.12.${v}.patch";
  in
  [
    {
      name = "stable-6.12.${v}";
      patch =
        if conflicts ? ${v} then
          pkgs.runCommand "patch-6.12.${v}-filtered.patch"
            {
              nativeBuildInputs = with pkgs.buildPackages; [
                patchutils
                xz
              ];
            }
            # Exclude conflicted ones
            ''
              xzcat ${incr} | filterdiff ${lib.concatMapStringsSep " " (f: "-x '*/${f}'") conflicts.${v}} > $out
            ''
        else
          incr;
    }
  ]
  ++ lib.optional (builtins.pathExists hand_fix) {
    name = "stable-6.12.${v}-starfive-hand-fix";
    patch = hand_fix;
  }
) (builtins.sort (p: q: p < q) (map lib.toInt (lib.attrNames hashes)))
