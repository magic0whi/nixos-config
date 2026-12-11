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
        lib.mapAttrsToList (slug: id: mkAddon slug id) const.browser_exts.firefox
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
