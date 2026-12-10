{
  const,
  lib,
  pkgs,
  xdgRel,
  ...
}:
{
  home.persistence."/persistent".directories = [
    # Browsers
    ".mozilla"
    "${xdgRel.configHome}/google-chrome"

    # VSCode
    ".vscode"
    "${xdgRel.configHome}/Code/User"
  ];
  ## BEGIN browsers.nix
  # https://github.com/nix-community/home-manager/blob/master/modules/programs/chromium.nix
  programs.google-chrome = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
    enable = true;
    # https://wiki.archlinux.org/title/Chromium#Native_Wayland_support
    commandLineArgs = [
      "--ozone-platform-hint=auto"
      "--enable-wayland-ime" # Make it use text-input-v1, which works for kwin 5.27 and weston
      # "--enable-features=Vulkan" # Enable hardware acceleration - vulkan api
    ];
  };
  programs.firefox = {
    enable = true;
    # TODO
    # policies = {
    #   DisableTelemetry = true;
    #   DisableFirefoxStudies = true;
    #   DisablePocket = true;
    #   DontCheckDefaultBrowser = true;
    #   OfferToSaveLogins = false;
    #   ExtensionSettings =
    #     let
    #       addon = name: uuid: {
    #         name = uuid;
    #         value = {
    #           install_url = "https://addons.mozilla.org/en-US/firefox/downloads/latest/${name}/latest.xpi";
    #           installation_mode = "normal_installed";
    #         };
    #       };
    #     in
    #     lib.attrsets.listToAttrs [
    #       # Extensions
    #       (addon "clearurls" "{74145f27-f039-47ce-a470-a662b129930a}")
    #       (addon "darkreader" "addon@darkreader.org")
    #       (addon "decentraleyes" "jid1-BoFifL9Vbdl2zQ@jetpack")
    #       (addon "i-dont-care-about-cookies" "jid1-KKzOGWgsW3Ao4Q@jetpack")
    #       (addon "keepassxc-browser" "keepassxc-browser@keepassxc.org")
    #       (addon "privacy-badger17" "jid1-MnnxcxisBPnSXQ@jetpack")
    #       (addon "tampermonkey" "firefox@tampermonkey.net")
    #       (addon "ublock-origin" "uBlock0@raymondhill.net")
    #       # Themes
    #       (addon "rose-pine-moon-modified" "{32aac792-0421-4e99-917a-c849311377ce}")
    #     ];
    # };

    # profiles.default = {
    #   id = 0;
    #   isDefault = true;
    #   settings = {
    #     "privacy.donottrackheader.enabled" = true;
    #     "toolkit.telemetry.enabled" = false;
    #     "browser.startup.page" = 3;
    #     "widget.use-xdg-desktop-portal.file-picker" = 1;
    #   };
    # };
  };
  ## END browsers.nix
  ## BEGIN vscode.nix
  programs.vscode = {
    enable = true;
    # Use gnome-keyring as password store
    package =
      if (!pkgs.stdenv.hostPlatform.isDarwin) then
        pkgs.vscode.override { commandLineArgs = [ "--password-store=gnome-libsecret" ]; }
      else
        pkgs.vscode;
    # Let vscode sync and update its configuration & extensions across devices, using github account
    profiles.default = {
      userSettings = {
        "editor.wordWrap" = "on";
        "editor.rulers" = with const.lineWidth; [
          soft
          hard
        ];
      };
      extensions = with pkgs.vscode-extensions; [ myriad-dreamin.tinymist ];
    };
  };
  # programs.joplin-desktop.enable = true; # Note taking app, https://joplinapp.org/help/
  ## END vscode.nix
}
