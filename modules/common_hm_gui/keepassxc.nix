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
    autostart = !pkgs.stdenv.hostPlatform.isDarwin; # For keyring
    # NOTE: This makes `keepassxc.ini` a read-only symlink into the Nix store, so changes made in the settings dialog
    # are not saved. Edit them here instead.
    settings = {
      Browser = {
        Enabled = true;
        # https://github.com/nix-community/home-manager/blob/5f5abf5eb8de62d954232f3797b5bf4505656b91/modules/programs/keepassxc.nix#L26-L32
        UpdateBinaryPath = false;
      };
      FdoSecrets = {
        Enabled = true; # Act as the Secret Service provider (the keyring)
        # Don't ask on every retrieval (e.g. Chrome Safe Storage on each launch)
        ConfirmAccessItem = false;
        ShowNotification = false;
      };
      GUI = {
        ApplicationTheme = "auto";
        ColorPasswords = true;
        CompactMode = false;
        MinimizeOnClose = true;
        ShowTrayIcon = true;
        TrayIconAppearance = "monochrome-light";
      };
      PasswordGenerator = {
        AdditionalChars = "_";
        AdvancedMode = false;
        Length = 15;
        LowerCase = true;
        SpecialChars = true;
        UpperCase = true;
      };
      Security = {
        IconDownloadFallback = true;
        LockDatabaseIdleSeconds = 1800;
        PasswordsHidden = false;
      };
    };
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
