{ lib, ... }: {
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

    # Union of the Web Store extensions installed in the UK/CN/HK/US/DE profiles.
    extensions = [
      "ddkjiahejlhfcafbddmgiahcphecmpfh" # uBlock Origin Lite
      "dhdgffkkebhmkfjojejmpbldmpobfkfo" # Tampermonkey
      "gfbliohnnapiefjpjlpjnehglfpaknnc" # Surfingkeys
      "oboonakemofpalcgghocfoadofidjkkk" # KeePassXC-Browser
      "pkehgijcmpdhfbdbbnkijodmdjhbjlgp" # Privacy Badger

      "ihdobppgelceaoeojmhpmbnaljhhmhlc" # Spoof Geolocation
      "kcabmhnajflfolhelachlflngdbfhboe" # Spoof Timezone

      "fhkphphbadjkepgfljndicmgdlndmoke" # Font Fingerprint Defender
      "kadocklfjjaaekpjhmpbkbjkhloacing" # WebGPU Fingerprint Defender
      "lanfdkkpgfjfdikkncbnojekcppdebfp" # Canvas Fingerprint Defender
      "niphfcamineobpiggefmngniahlpipah" # ClientRects Fingerprint Defender
      "olnbjpaejebpnokblkepbphhembdicik" # WebGL Fingerprint Defender
      "pcbjiidheaempljdefbdplebgdgpjcbe" # AudioContext Fingerprint Defender

      "kpbnombpnpcffllnianjibmpadjolanh" # ACG Helper
      "jklfcpboamajpiikgkbjcnnnnooefbhh" # pakku
      "mpkodccbngfoacfalldjimigbofkhgjn" # Aria2 Explorer
      "cclelndahbckbenkjhflpdbgdldlbecc" # Get cookies.txt LOCALLY
      "ecanpcehffngcegjmadlcijfolapggal" # IPvFoo
      "iidnbdjijdkbmajdffnidomddglmieko" # Quillbot
      "ponfpcnoihfmfllpaingbgckeeldkhle" # Enhancer for YouTube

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
