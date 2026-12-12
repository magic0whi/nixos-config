{ pkgs, xdgRel, ... }:
{
  home.persistence."/persistent".directories = [
    "${xdgRel.configHome}/keepassxc"
    "${xdgRel.cacheHome}/keepassxc" # Recently opened databases and last-used state
  ];
  programs.keepassxc = {
    enable = true;
    # https://github.com/NixOS/nixpkgs/issues/241103#issuecomment-7109669782
    # If you have Developer Subscription: https://github.com/tjni/nix-darwin-codesign
    package =
      if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs.stdenv.mkDerivation rec {
          pname = "keepassxc-bin";
          version = pkgs.keepassxc.version;

          src = pkgs.fetchurl {
            url = "https://github.com/keepassxreboot/keepassxc/releases/download/${version}/KeePassXC-${version}-1-arm64.dmg";
            sha256 = "hfDnXiWO9RPw/H9b9HDK0JQ7fX6BkbIXH5iYrTLmK5w=";
          };

          nativeBuildInputs = [ pkgs.undmg ];

          sourceRoot = ".";

          installPhase = ''
            set -e
            runHook preInstall
            mkdir -p "$out/Applications"
            cp -r -- *.app "$out/Applications/"
            runHook postInstall
          '';

          dontFixup = true; # Official KeePassXC.dmg is notarized.
        }
      else
        pkgs.keepassxc;
  };
}
