{
  lib,
  pkgs,
  ...
}:
{
  boot.binfmt = {
    # Cross compilation. Never register the host's own system: its magic would match every native binary and
    # route it through qemu
    emulatedSystems = lib.remove pkgs.stdenv.hostPlatform.system [
      "x86_64-linux"
      "riscv64-linux"
      "aarch64-linux"
    ];

    # For riscv64 container
    # registrations = lib.mkIf config.virtualisation.podman.enable {
    #   riscv64-linux = {
    #     interpreter = "${pkgs.pkgsStatic.qemu-user}/bin/qemu-riscv64";
    #     fixBinary = true;
    #     wrapInterpreterInShell = false;
    #   };
    # };
  };
}
