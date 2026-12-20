{ const, ... }: {
  # Home Manager cannot manage `google-chrome` policies or extensions on Linux;
  programs.chromium = {
    enable = true;
    # Everything lands in policies/managed, so the native options and `extraOpts` are equivalent
    extraOpts = const.chromePolicies;
  };
}
