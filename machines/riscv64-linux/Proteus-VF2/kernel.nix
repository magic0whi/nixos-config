# StarFive's vendor kernel: mainline still lacks the JH7110 display pipeline (DC8200 +
# Inno HDMI nodes) and the ESWIN ECR6600U USB WiFi driver of the bundled dongle.
# Pinned to the tip of `JH7110_VisionFive2_6.12.y_devel`, which is also the commit the
# `JH7110_VF2_6.12_v6.0.0` SDK (our U-Boot/OpenSBI) builds. That tree is 6.12.5;
# `_kernel/stable.nix` brings it up to the latest 6.12.y.
{ lib, pkgs, ... }:
{
  boot.kernelPackages = pkgs.linuxPackagesFor (
    pkgs.buildLinux {
      version = "6.12.122-starfive";
      modDirVersion = "6.12.122";
      src = pkgs.fetchFromGitHub {
        owner = "starfive-tech";
        repo = "linux";
        rev = "4cecf169f38eb94b40e307f5f870055e4d9d64f1";
        hash = "sha256-mdQcJQVnAxnHnI1at8bytLoCUe7lf9FksfyNFf3tpgw=";
      };
      defconfig = "starfive_visionfive2_defconfig";
      structuredExtraConfig = with lib.kernel; {
        # The vendor defconfig leaves these off; NixOS uses them here (`security.lsm`,
        # `services.scx-loader`)
        SECURITY = yes;
        SECURITY_LANDLOCK = yes;
        SECURITY_YAMA = yes;
        BPF_LSM = yes;
        BPF_JIT = yes;
        SCHED_CLASS_EXT = yes;

        # These configs set by the vendor defconfig; builds drivers for other platforms
        # and turns on RANDSTRUCT_FULL, whose GCC plugin uses `CONST_CAST` (removed
        # in GCC 16)
        COMPILE_TEST = no;
        RANDSTRUCT_NONE = yes;
        GCC_PLUGINS = no;

        # StarFive's copy builds another `ov5640.ko`, clashing with mainline's
        # `VIDEO_OV5640` module, which drives the same sensor
        VIN_SENSOR_OV5640 = no;
      };
      kernelPatches =
        import ./_kernel/stable.nix { inherit lib pkgs; }
        ++ (with pkgs.kernelPatches; [
          bridge_stp_helper
          request_key_helper
        ])
        # Fixes from cwt's Arch Linux kernel, built from the same vendor tag
        ++
          lib.mapAttrsToList
            (name: hash: {
              inherit name;
              patch = pkgs.fetchurl {
                url = "https://raw.githubusercontent.com/cwt-vf2/linux-cwt-starfive-vf2/d25d65d3ecd0a6f3a484b049c49996713b29a121/linux-${name}.patch";
                inherit hash;
              };
            })
            {
              # `tda998x_pin.c` passes an undeclared table to `MODULE_DEVICE_TABLE`, which
              # breaks it as a module (`autoModules`)
              "04-fix_broken_gpu-drm-i2c-tda998x" = "sha256-yj+qkXs1kuzSseOPbzgh2X6eZkdSuTzmfg69I/+DaVo=";
              "06-fix_drm_img_rogue_buffer_overflow" = "sha256-yQ71ri7fWVSX4jBQtmgMoVsc85n8haMiwbO+0R2/s2g=";
              # StarFive's camera sensor drivers (turned on by `autoModules`) still use
              # `i2c_driver.probe_new`, removed in Linux 6.6
              "07-fix_starfive_v4l2_for_6.12_kernel" = "sha256-1uw6JHq5llU4cVMrOCa1AFZk6SNENEaPbcgj3tXa/3g=";
            }
        ++ [
          {
            name = "img-rogue-notintermediate";
            patch = ./_kernel/img-rogue-notintermediate.patch;
          }
          {
            name = "img-rogue-no-werror";
            patch = ./_kernel/img-rogue-no-werror.patch;
          }
          {
            name = "img-rogue-assign-str";
            patch = ./_kernel/img-rogue-assign-str.patch;
          }
          {
            name = "ecrnx-link-id";
            patch = ./_kernel/ecrnx-link-id.patch;
          }
          {
            name = "vendor-wifi-set-monitor-channel";
            patch = ./_kernel/vendor-wifi-set-monitor-channel.patch;
          }
          {
            name = "purgatory-memcpy-cflags";
            patch = ./_kernel/purgatory-memcpy-cflags.patch;
          }
        ];
      extraMeta.branch = "6.12";
    }
  );

  # Loaded by the ECR6600U driver on probe; not in linux-firmware
  hardware.firmware = [
    (pkgs.runCommand "ecr6600u-firmware" { } ''
      install -Dm644 ${
        pkgs.fetchurl {
          url = "https://raw.githubusercontent.com/starfive-tech/buildroot/70e7c10de57195237ee4ae95f3c87637a39429b0/package/starfive/starfive-firmware/ECR6600U-usb-wifi/ECR6600U_transport.bin";
          hash = "sha256-hYn8kUdFCoB8osOEOjoYGvnyOPWpXbSLxs2a3PnevpY=";
        }
      } $out/lib/firmware/ECR6600U_transport.bin
    '')
  ];
}
