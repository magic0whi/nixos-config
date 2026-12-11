{
  lib,
  const,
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
      ExtensionSettings = lib.attrsets.listToAttrs (
        lib.mapAttrsToList (slug: ids: mkAddon slug ids.firefox) const.browser_exts
        ++ [
          (mkAddon "clearurls" "{74145f27-f039-47ce-a470-a662b129930a}") # ClearURLs
          (mkAddon "search-by-image" "{2e5ff8c8-32fe-46d0-9fc8-6b8986621f3c}") # Search by Image
          # Only in the previous TODO list, not installed yet
          (mkAddon "darkreader" "addon@darkreader.org") # darkreader (not installed)
          (mkAddon "decentraleyes" "jid1-BoFifL9Vbdl2zQ@jetpack") # decentraleyes (not installed)
          (mkAddon "i-dont-care-about-cookies" "jid1-KKzOGWgsW3Ao4Q@jetpack") # i-dont-care-about-cookies (not installed)
          # Previously disabled in the live profile
          (mkAddon "languagetool" "languagetool-webextension@languagetool.org") # AI Grammar Checker & Paraphraser – LanguageTool
          (mkAddon "augmented-steam" "{1be309c5-3e4f-4b99-927d-bb500eb4fa88}") # Augmented Steam
          (mkAddon "cookies-txt" "{12cf650b-1822-40aa-bff0-996df6948878}") # cookies.txt
          (mkAddon "foxyproxy-standard" "foxyproxy@eric.h.jung") # FoxyProxy
          (mkAddon "header-editor" "headereditor-amo@addon.firefoxcn.net") # Header Editor
          (mkAddon "return-youtube-dislikes" "{762f9885-5a13-4abd-9c77-433dcd38b8fd}") # Return YouTube Dislike
          (mkAddon "steam-database" "firefox-extension@steamdb.info") # SteamDB
        ]
      );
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
