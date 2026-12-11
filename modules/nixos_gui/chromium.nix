{ lib, const, ... }: {
  # Home Manager cannot manage `google-chrome` policies or extensions on Linux;
  programs.chromium = {
    enable = true;

    defaultSearchProviderEnabled = true;
    defaultSearchProviderSearchURL = lib.concatStrings [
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

    extensions = lib.mapAttrsToList (_: ids: ids.chrome) const.browser_exts ++ [
      "kadocklfjjaaekpjhmpbkbjkhloacing" # WebGPU Fingerprint Defender
      "niphfcamineobpiggefmngniahlpipah" # ClientRects Fingerprint Defender

      "kpbnombpnpcffllnianjibmpadjolanh" # ACG Helper
      "mpkodccbngfoacfalldjimigbofkhgjn" # Aria2 Explorer
      "cclelndahbckbenkjhflpdbgdldlbecc" # Get cookies.txt LOCALLY
      "iidnbdjijdkbmajdffnidomddglmieko" # Quillbot
    ];

    extraOpts = {
      DefaultSearchProviderName = "Google";
      DefaultSearchProviderKeyword = "google.com";

      DefaultBrowserSettingEnabled = false; # Don't check default browser
      PasswordManagerEnabled = false; # Don't offer save logins

      # Telemetry
      MetricsReportingEnabled = false;
      UrlKeyedAnonymizedDataCollectionEnabled = false;
      SearchSuggestEnabled = false; # Improve search suggestions
    };
  };
}
