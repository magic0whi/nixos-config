lib:
let
  ip_rule_filter = rule: !(rule ? ip_cidr || rule ? network || rule ? port);
in
{
  ## BEGIN pkgs agnostic functions
  # NOTE: Don't put IP related rules along with other things as it would filter the whole rule
  # NOTE: in 1.14, there is a new feature evaluate, which allows query DNS result and use the result to do IP matches
  # later
  mkSbRules =
    filterIPRule: out: rules:
    map (rule: (if filterIPRule then { server = out; } else { outbound = out; }) // rule) (
      if filterIPRule then builtins.filter ip_rule_filter rules else rules
    );
  mkSbRules' =
    filterIPRule: defCfg: rules:
    map (rule: defCfg // rule) (if filterIPRule then builtins.filter ip_rule_filter rules else rules);

  # Generate one `nix.buildMachines` entry (See modules/nixos_headless/remote-build.nix)
  mkBuildMachineCfg =
    {
      config,
      const,
      machineConfigs,
    }:
    hostname: {
      # Log in to the builder's restricted `nix.sshServe` user (`nix-ssh`, forced to
      # `nix-daemon --stdio`) with this machine's own SSH host key, so no personal key
      # has to live here. The builder authorizes the key from `const.networking.knownHosts`
      # (`modules/services/nix-ssh-serve.nix`)
      hostName = with const.networking.allHostAddrs.${hostname}; easytier.ipv6NoCidr or easytier.ipv4NoCidr or hostname;
      sshUser = "nix-ssh";
      sshKey = builtins.head config.sops.age.sshKeyPaths;
      protocol = "ssh-ng";
      # Advertise what the builder's own daemon accepts, so Nix only offloads builds
      # it can take. Every builder must set `nix.settings.system-features` correctly.
      # All available system features are poorly documentd here:
      # https://github.com/NixOS/nix/blob/e503ead/src/libstore/globals.hh#L673-L687
      supportedFeatures = machineConfigs.${hostname}.config.nix.settings.system-features;
    };

  # Use path relative to the root of the project
  relToRoot = lib.path.append ../.;

  scanPath =
    path:
    map (fn: path + "/${fn}") (
      builtins.attrNames (
        lib.filterAttrs
          # Exclude if `_` prefix, include directories and *.nix, exclude default.nix
          (e: t: !(lib.hasPrefix "_" e) && ((t == "directory") || ((lib.hasSuffix ".nix" e) && (e != "default.nix"))))
          (builtins.readDir path)
      )
    );

  # `home.persistence` and `environment.persistence.*.users` entries are always resolved
  # relative to the user's home directory, so an XDG path has to be rewritten that way
  xdgRelTo =
    xdgCfg: homeDir:
    let
      rel = lib.removePrefix "${toString homeDir}/";
    in
    {
      configHome = rel xdgCfg.configHome;
      dataHome = rel xdgCfg.dataHome;
      cacheHome = rel xdgCfg.cacheHome;
      stateHome = rel xdgCfg.stateHome;
    };

  # Merge definitions with the module system, i.e. `lib.mkMerge` outside a module
  evalMerge =
    {
      type ? lib.types.anything,
    }:
    def:
    (lib.evalModules {
      modules = lib.singleton {
        options.out = lib.mkOption { inherit type; };
        config.out = lib.mkMerge def;
      };
    }).config.out;

  getUriPort =
    uri:
    let
      # 1. Strip scheme ("https://", "http://", etc.)
      # Use `lib.drop` instead of `builtins.head` for edge cases like "https://proxy.example.com:8081/https://github.com"
      strip_scheme =
        let
          _stripe_scheme = lib.drop 1 (lib.splitString "://" uri);
        in
        # Handle edge case for bare host and port, e.g. "127.0.0.1:3903"
        if builtins.length _stripe_scheme > 0 then builtins.head _stripe_scheme else uri;
      # 2. Take only the authority+path portion before any "?" or "#".
      # For edge cases like ("https://example.com:8081?foo=bar", "https://example.com:8081?foo=bar")
      authority_path = builtins.head (lib.splitString "?" (builtins.head (lib.splitString "#" strip_scheme)));
      # 3. Take only the authority (before the first "/")
      authority = builtins.head (lib.splitString "/" authority_path);
      # 4. Strip IPv6 bracket notation before splitting on ":". e.g. "[::1]:8080" -> ["[::1" ":8080"] -> ":8080"
      authority_no_bracket = lib.last (lib.splitString "]" authority);
      # 5. Strip domain.
      port =
        let
          _port = lib.drop 1 (lib.splitString ":" authority_no_bracket);
        in
        if builtins.length _port > 0 then builtins.head _port else null; # Handle edge cases like "example.com" -> []
      # port = lib.last (lib.splitString ":" authority_no_bracket);
      # 6. Fallback process
      scheme = builtins.head (lib.splitString "://" uri);
      # in if builtins.match "[0-9]+" port != null then lib.toInt port
    in
    if port != null then
      lib.toInt port
    else if scheme == "https" then
      443
    else if scheme == "http" then
      80
    else if scheme == "ftp" then
      21
    else if scheme == "ssh" then
      22
    else
      null;

  mkDeployNode =
    {
      nics,
      nixosCfg,
      isDarwin ? false,
    }:
    {
      hostname = nics.easytier.ipv6NoCidr or nics.easytier.ipv4NoCidr or nixosCfg.config.networking.hostName;
      sshUser = "root";
      interactiveSudo = false; # I use the root user to ssh deploy
      profiles.system = {
        path = nixosCfg.pkgs.deploy-rs.lib.activate.${if isDarwin then "darwin" else "nixos"} nixosCfg;
        user = "root";
      };
    };

  mkCaddyVHost = rootPath: {
    listenAddresses = [
      "127.0.0.1"
      "[::1]"
    ];
    extraConfig = ''
      # respond "Hello, world!" # For debug
      root * ${rootPath}

      # file_server directive is required if serve static files from disk
      file_server
      # If you want directory listings
      # file_server browse

      # Enable compress, default zstd
      encode
    '';
  };

  toEnv = lib.generators.toKeyValue { };
  toYAML = lib.generators.toYAML { };
  toINI = lib.generators.toINI { };
  toConf = with lib.generators; toKeyValue { mkKeyValue = mkKeyValueDefault { } " = "; };
  escapeStr = str: "'${str}'";
  ## END pkgs agnostic functions
  ## BEGIN pkgs dependent functions
  mkForPkgs = pkgs: {
    # Create a symlink of dir/file out of /nix/store (with prefix `custom_`)
    mkOutOfStoreSymlink =
      path:
      let
        path_str = toString path;
        # Filter unsafe chars
        store_filename =
          path:
          let
            safe_chars = [
              "+"
              "."
              "_"
              "?"
              "="
            ]
            ++ lib.lowerChars
            ++ lib.upperChars
            ++ lib.stringToCharacters "0123456789";
            gen_empt_lst = len: builtins.genList (_: "") (builtins.length len);
            # `builtins.replaceStrings` filters `safe_chars` out
            unsafe_chars = lib.stringToCharacters (builtins.replaceStrings safe_chars (gen_empt_lst safe_chars) path);
            safe_name = builtins.replaceStrings unsafe_chars (gen_empt_lst unsafe_chars) path;
          in
          "custom_" + safe_name;
        name = store_filename (baseNameOf path_str);
      in
      pkgs.runCommandLocal name { } "ln -s ${lib.escapeShellArg path_str} $out";

    # Args to generate nixosSystem/darwinSystem
    mkOsConfiguration_unwrapped =
      inputs:
      {
        name,
        machineConfigs ? (throw "Are you forget to import `machineConfigs` in the machine's apex config?"),
        mylib,
        mypkg,
        const,
        machinePath,
        system ? pkgs.stdenv.hostPlatform.system,
        modules,
        hmModules ? [ ],
        overlays ? [ ],
        specialArgs ? { },
      }:
      let
        special_args = {
          inherit
            inputs
            machineConfigs
            mylib
            mypkg
            const
            ;
          # NOTE: Problem: Bumping nixos-secrets changed the store path of inputs.nixos-secrets,
          # that rebuilt nss-cacert and cascaded into every service using it.
          # Convert to an attrSet to solve the problem
          mySecrets =
            let
              mk_secret_tree =
                dir:
                builtins.mapAttrs (
                  name: type:
                  let
                    full_path = "${dir}/${name}";
                  in
                  if type == "directory" then
                    mk_secret_tree full_path
                  else
                    builtins.path {
                      path = full_path;
                      name = lib.strings.sanitizeDerivationName name;
                    }
                ) (builtins.readDir dir);
            in
            mk_secret_tree inputs.nixos-secrets;
        }
        // specialArgs;
      in
      {
        inherit system;
        specialArgs = special_args;
        # Filter out the files with `impermanence.nix` suffix. If it's not a path or string (i.e. an attribute set),
        # return true immediately to keep it
        modules =
          modules
          ++ [
            {
              nixpkgs = { inherit overlays; };
              imports = mylib.scanPath machinePath;
              networking.hostName = name;
            }
          ]
          ++ (lib.optionals ((lib.length hmModules) > 0) [
            inputs.home-manager.${if pkgs.stdenv.hostPlatform.isDarwin then "darwinModules" else "nixosModules"}.home-manager
            {
              home-manager.backupFileExtension = "home-manager.backup";
              home-manager.extraSpecialArgs = special_args;
              # `_module.args` (not `extraSpecialArgs`): shared modules are
              # evaluated once per Home Manager user, so `config` below is that
              # user's own config and every user gets its own `$HOME`/`xdg` values.
              # `mylib.xdgRelTo` stays available for the system modules.
              home-manager.sharedModules = lib.singleton (
                { config, ... }: { _module.args.xdgRel = mylib.xdgRelTo config.xdg config.home.homeDirectory; }
              );
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users."${const.username}".imports =
                hmModules ++ lib.optional (builtins.pathExists (machinePath + "/_hm")) (machinePath + "/_hm");
            }
          ]);
      };
  };
  ## END pkgs dependent functions
}
