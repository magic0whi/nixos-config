# Google Chrome enterprise policies, shared by the NixOS `programs.chromium` module
# (which writes them to /etc/opt/chrome/policies/managed) and the macOS configuration
# profile (see modules/common_hm_gui/chrome.nix)
# Policy reference: https://chromeenterprise.google/policies/
lib: extensions: {
  DefaultSearchProviderEnabled = true;
  DefaultSearchProviderName = "Google";
  DefaultSearchProviderKeyword = "google.com";
  DefaultSearchProviderSearchURL = lib.concatStrings [
    "{google:baseURL}"
    "search?q={searchTerms}"
    "&{google:RLZ}"
    "{google:originalQueryForSuggestion}"
    "{google:assistedQueryStats}"
    "{google:searchFieldtrialParameter}"
    "{google:language}"
    "{google:prefetchSource}"
    "{google:searchClient}"
    "{google:sourceId}"
    "{google:searchSource}"
    "{google:contextualSearchVersion}"
    "ie={inputEncoding}"
  ];

  ExtensionSettings = lib.genAttrs extensions (_: {
    installation_mode = "normal_installed";
    update_url = "https://clients2.google.com/service/update2/crx";
  });

  DefaultBrowserSettingEnabled = false; # Don't check default browser
  PasswordManagerEnabled = false; # Don't offer save logins

  # Telemetry
  MetricsReportingEnabled = false;
  UrlKeyedAnonymizedDataCollectionEnabled = false;
  SearchSuggestEnabled = false; # Improve search suggestions
}
