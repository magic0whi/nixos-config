{
  lib,
  pkgs,
  ...
}:
let
  # https://mozilla.github.io/policy-templates/#extensionsettings
  mkAddon = slug: id: {
    name = id;
    value = {
      install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
      installation_mode = "normal_installed";
    };
  };
in
{
  # home.persistence."/persistent".directories = [ ".mozilla" ];

  programs.firefox = {
    enable = true;
    # configPath = ".mozilla/firefox"; Home Manager 26.05 defaults to ~/.config/mozilla/firefox

    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DontCheckDefaultBrowser = true;
      OfferToSaveLogins = false;
      ExtensionSettings = lib.attrsets.listToAttrs [
        # Enabled in the live profile
        (mkAddon "audioctx-fingerprint-defender" "{ab0ae774-f22f-479b-9b1b-6aff11bf6f5c}") # AudioContext Fingerprint Defender
        (mkAddon "canvas-fingerprint-defender" "{94249bf3-29a3-4bb5-aa30-013883e8f2f4}") # Canvas Fingerprint Defender
        (mkAddon "clearurls" "{74145f27-f039-47ce-a470-a662b129930a}") # ClearURLs
        (mkAddon "font-fingerprint-defender" "{96ef5869-e3ba-4d21-b86e-21b163096400}") # Font Fingerprint Defender
        (mkAddon "keepassxc-browser" "keepassxc-browser@keepassxc.org") # KeePassXC-Browser
        (mkAddon "privacy-badger17" "jid1-MnnxcxisBPnSXQ@jetpack") # Privacy Badger
        (mkAddon "search-by-image" "{2e5ff8c8-32fe-46d0-9fc8-6b8986621f3c}") # Search by Image
        (mkAddon "spoof-geolocation" "{61173a74-ece7-4ef3-86a7-525538b78430}") # Spoof Geolocation
        (mkAddon "surfingkeys_ff" "{a8332c60-5b6d-41ee-bfc8-e9bb331d34ad}") # Surfingkeys
        (mkAddon "tampermonkey" "firefox@tampermonkey.net") # Tampermonkey
        (mkAddon "ublock-origin" "uBlock0@raymondhill.net") # uBlock Origin
        (mkAddon "webgl-fingerprint-defender" "{2cf5dbed-78fe-4bd5-9524-38fdf837be98}") # WebGL Fingerprint Defender
        # Only in the previous TODO list, not installed yet
        (mkAddon "darkreader" "addon@darkreader.org") # darkreader (not installed)
        (mkAddon "decentraleyes" "jid1-BoFifL9Vbdl2zQ@jetpack") # decentraleyes (not installed)
        (mkAddon "i-dont-care-about-cookies" "jid1-KKzOGWgsW3Ao4Q@jetpack") # i-dont-care-about-cookies (not installed)
        # Installed but disabled in the live profile - uncomment to enable
        # (addon "languagetool" "languagetool-webextension@languagetool.org") # AI Grammar Checker & Paraphraser – LanguageTool (disabled in the live profile)
        # (addon "augmented-steam" "{1be309c5-3e4f-4b99-927d-bb500eb4fa88}") # Augmented Steam (disabled in the live profile)
        # (addon "cookies-txt" "{12cf650b-1822-40aa-bff0-996df6948878}") # cookies.txt (disabled in the live profile)
        # (addon "enhancer-for-youtube" "enhancerforyoutube@maximerf.addons.mozilla.org") # Enhancer for YouTube™ (disabled in the live profile)
        # (addon "foxyproxy-standard" "foxyproxy@eric.h.jung") # FoxyProxy (disabled in the live profile)
        # (addon "header-editor" "headereditor-amo@addon.firefoxcn.net") # Header Editor (disabled in the live profile)
        # (addon "ipvfoo" "ipvfoo@pmarks.net") # IPvFoo (disabled in the live profile)
        # (addon "pakkujs" "{646d57f4-d65c-4f0d-8e80-5800b92cfdaa}") # pakku：哔哩哔哩弹幕过滤器 (disabled in the live profile)
        # (addon "return-youtube-dislikes" "{762f9885-5a13-4abd-9c77-433dcd38b8fd}") # Return YouTube Dislike (disabled in the live profile)
        # (addon "spoof-timezone" "{55f61747-c3d3-4425-97f9-dfc19a0be23c}") # Spoof Timezone (disabled in the live profile)
        # (addon "steam-database" "firefox-extension@steamdb.info") # SteamDB (disabled in the live profile)
      ];
    };

    profiles.default = {
      id = 0;
      extensions.force = true;
      settings = {
        "accessibility.typeaheadfind.flashBar" = 0;
        "browser.bookmarks.showMobileBookmarks" = true;
        "browser.newtabpage.activity-stream.showSponsored" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
        "browser.newtabpage.pinned" = [
          {
            url = "https://google.com";
            label = "@google";
            searchTopSite = true;
            baseDomain = "google.com";
          }
          {
            url = "https://baidu.com";
            label = "@百度";
            searchTopSite = true;
          }
        ];
        "browser.search.serpEventTelemetryCategorization.regionEnabled" = false;
        "browser.startup.page" = 3;
        "browser.theme.toolbar-theme" = 0;
        "browser.translations.automaticallyPopup" = false;
        "browser.translations.neverTranslateLanguages" = "en";
        "browser.urlbar.placeholderName" = "Google";
        "browser.urlbar.placeholderName.private" = "Google";
        "dom.forms.autocomplete.formautofill" = true;
        "extensions.formautofill.creditCards.enabled" = false;
        "general.autoScroll" = true;
        "intl.accept_languages" = "zh-cn";
        "media.eme.enabled" = true;
        "network.dns.disablePrefetch" = true;
        "network.http.speculative-parallel-limit" = 0;
        "network.prefetch-next" = false;
        "privacy.clearOnShutdown_v2.formdata" = true;
        "privacy.donottrackheader.enabled" = true;
        "privacy.globalprivacycontrol.enabled" = true;
        "sidebar.main.tools" = "opentabs,bookmarks,aichat,history,syncedtabs,passwords";
        "sidebar.visibility" = "hide-on-close";
      };
    };
  };
}
