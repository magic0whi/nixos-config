# Browser extensions, keyed by their AMO slug.
# Browser-only extensions omit the other browser's attribute.
# TIP: to retrieve an extension's ID:
# - Firefox:
#   - about:support#addons
#   - `curl -s "https://addons.mozilla.org/api/v5/addons/addon/ublock-origin/" | jq -r '.guid'`
# - Chrome:
#   - chrome://extensions (enable Developer mode)
#   - https://chromewebstore.google.com/detail/<name>/ddkjiahejlhfcafbddmgiahcphecmpfhC
lib:
let
  exts = {
    # Privacy
    audioctx-fingerprint-defender = {
      chrome = "pcbjiidheaempljdefbdplebgdgpjcbe";
      firefox = "{ab0ae774-f22f-479b-9b1b-6aff11bf6f5c}";
    };
    canvas-fingerprint-defender = {
      chrome = "lanfdkkpgfjfdikkncbnojekcppdebfp";
      firefox = "{94249bf3-29a3-4bb5-aa30-013883e8f2f4}";
    };
    font-fingerprint-defender = {
      chrome = "fhkphphbadjkepgfljndicmgdlndmoke";
      firefox = "{96ef5869-e3ba-4d21-b86e-21b163096400}";
    };
    webgl-fingerprint-defender = {
      firefox = "{2cf5dbed-78fe-4bd5-9524-38fdf837be98}";
      chrome = "olnbjpaejebpnokblkepbphhembdicik";
    };

    privacy-badger17 = {
      firefox = "jid1-MnnxcxisBPnSXQ@jetpack";
      chrome = "pkehgijcmpdhfbdbbnkijodmdjhbjlgp";
    };
    ublock-origin = {
      firefox = "uBlock0@raymondhill.net";
      chrome = "ddkjiahejlhfcafbddmgiahcphecmpfh";
    };

    spoof-geolocation = {
      firefox = "{61173a74-ece7-4ef3-86a7-525538b78430}";
      chrome = "ihdobppgelceaoeojmhpmbnaljhhmhlc";
    };
    spoof-timezone = {
      firefox = "{55f61747-c3d3-4425-97f9-dfc19a0be23c}";
      chrome = "kcabmhnajflfolhelachlflngdbfhboe";
    };

    i-dont-care-about-cookies = {
      chrome = "fihnjjcciajhdojfnbdddfaoknhalnja";
      firefox = "jid1-KKzOGWgsW3Ao4Q@jetpack";
    };
    decentraleyes = {
      chrome = "ldpochfccmkkmhdbclfhpagapcfdljkj";
      firefox = "jid1-BoFifL9Vbdl2zQ@jetpack";
    };

    # Enhancement
    augmented-steam = {
      chrome = "dnhpnfgdlenaccegplpojghhmaamnnfp";
      firefox = "{1be309c5-3e4f-4b99-927d-bb500eb4fa88}";
    };
    enhancer-for-youtube = {
      chrome = "ponfpcnoihfmfllpaingbgckeeldkhle";
      firefox = "enhancerforyoutube@maximerf.addons.mozilla.org";
    };
    pakkujs = {
      chrome = "jklfcpboamajpiikgkbjcnnnnooefbhh";
      firefox = "{646d57f4-d65c-4f0d-8e80-5800b92cfdaa}";
    };
    return-youtube-dislikes = {
      chrome = "gebbhagfogifgggkldgodflihgfeippi";
      firefox = "{762f9885-5a13-4abd-9c77-433dcd38b8fd}";
    };
    steam-database = {
      chrome = "kdbmhfkmnlmbkgbabkdealhhbfhlmmon";
      firefox = "firefox-extension@steamdb.info";
    };

    # Tools
    aria2-explorer = {
      chrome = "mpkodccbngfoacfalldjimigbofkhgjn";
      firefox = "nicong@aspect.dev";
    };
    ipvfoo = {
      chrome = "ecanpcehffngcegjmadlcijfolapggal";
      firefox = "ipvfoo@pmarks.net";
    };
    keepassxc-browser = {
      chrome = "oboonakemofpalcgghocfoadofidjkkk";
      firefox = "keepassxc-browser@keepassxc.org";
    };
    surfingkeys_ff = {
      chrome = "gfbliohnnapiefjpjlpjnehglfpaknnc";
      firefox = "{a8332c60-5b6d-41ee-bfc8-e9bb331d34ad}";
    };
    tampermonkey = {
      chrome = "dhdgffkkebhmkfjojejmpbldmpobfkfo";
      firefox = "firefox@tampermonkey.net";
    };
    get-cookies-txt-locally = {
      chrome = "cclelndahbckbenkjhflpdbgdldlbecc";
      firefox = "{ac87cfd8-47b1-4401-b32e-f033af5ed96b}";
    };
    search-by-image = {
      chrome = "cnojnbdhbhnkbcieeekonklommdnndci";
      firefox = "{2e5ff8c8-32fe-46d0-9fc8-6b8986621f3c}";
    };
    header-editor-lite = {
      chrome = "eningockdidmgiojffjmkdblpjocbhgh?hl=ja";
      firefox = "headereditor-v3-amo@addon.firefoxcn.net";
    };
    foxyproxy-standard = {
      chrome = "gcknhkkoolaabfmlnjonogaaifnjlfnp";
      firefox = "foxyproxy@eric.h.jung";
    };

    # Firefox-only extensions
    clearurls.firefox = "{74145f27-f039-47ce-a470-a662b129930a}";

    # Chrome-only extensions
    webgpu-fingerprint-defender.chrome = "kadocklfjjaaekpjhmpbkbjkhloacing";
    clientrects-fingerprint-defender.chrome = "niphfcamineobpiggefmngniahlpipah";

    acg-helper.chrome = "kpbnombpnpcffllnianjibmpadjolanh";
    quillbot.chrome = "iidnbdjijdkbmajdffnidomddglmieko";
  };
  filter = browser: lib.filterAttrs (_: ext: ext ? "${browser}");
in
{
  firefox = lib.mapAttrs (_: browser: browser.firefox) (filter "firefox" exts);
  chrome = lib.mapAttrsToList (_: browser: browser.chrome) (filter "chrome" exts);
}
