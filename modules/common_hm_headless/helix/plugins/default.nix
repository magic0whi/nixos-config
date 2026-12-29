{ inputs, mylib, ... }: { imports = [ inputs.helix-plugins.homeManagerModules.default ] ++ mylib.scanPath ./.; }
