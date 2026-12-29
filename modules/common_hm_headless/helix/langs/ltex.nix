# Shared by the latex and markdown languages
{
  programs.helix.languages.language-server.ltex = {
    command = "ltex-ls-plus";
    config.ltex = {
      hiddenFalsePositives.en-US = [ ''{"rule": "UPPERCASE_SENTENCE_START", "sentence": "^[a-z][a-z0-9-_]+$"}'' ];
      dictionary.en-US = [
        "Anki"
        "BDRip"
        "Btrfs"
        "Deblocking"
        "Filesystem"
        "Firecrawl"
        "Gamescope"
        "Ingsoc"
        "MYBank"
        "MangoHud"
        "NVENC"
        "Noogle"
        "Paperless-ngx"
        "Quantizer"
        "Solaris"
        "Subpixel"
        "Syme"
        "Zhuyin"
        "antiderivatives"
        "attrset"
        "bitrate"
        "bitrates"
        "difftastic"
        "dnodes"
        "filesystem"
        "fixup"
        "integrand"
        "keyring"
        "nix-darwin"
        "nixos-config"
        "nixpkgs"
        "primops"
        "quantizer"
        "quantizers"
        "ripgrep"
        "speakwritten"
        "subdeck"
        "subinterval"
        "subintervals"
        "systemd-nspawn"
        "unstage"
        "vdev"
        "worktree"
        "zpool"
      ];
    };
  };
}
