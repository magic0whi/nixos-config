# NixOS Configurations Flake

Personal NixOS and nix-darwin system configurations.

## Notice: Something that makes this nixos-config a little different

- In order to make NS subdomain declaration molecular. I need a global option that shares across machines. e.g., for
  [`modules/vars/host-addrs.nix`](./modules/variables/host-addrs.nix), the implementation
  [`const/networking.nix`](./const/networking.nix) utilize `lib.evalModules` to merge all options
  `config.vars.hostAddrs.*` under `nixosConfigurations.*` (and `darwinConfigurations.*`)

## Installation

1. **Review and customize disko configuration:**

```bash
hx machines/<system>/<hostname>/disko-config.nix
```

2. **Generate & Modify `hardware-configuration.nix`**

```bash
sudo nixos-generate-config --show-hardware-config
```

3. **Install NixOS:**

```bash
sudo nixos-install --flake .#<hostname>
```

4. **Move critical files to `/mnt/persistent`:**

```bash
sudo mv /mnt/etc/ssh/* /mnt/persistent/etc/ssh/
sudo mv /mnt/etc/machine-id /mnt/persistent/etc/machine-id
sudo mv /mnt/var/l{ib,og} /mnt/persistent/var/
```

Or use `nixos-anywhere` for unattended installation (example using `Proteus-NixOS-0`):

```bash
IP=11.4.51.4
Machine=Proteus-NixOS-0
nix run nixpkgs#nixos-anywhere -- -f .#$Machine --phases kexec proteus@$IP \
  --kexec https://github.com/nix-community/nixos-images/releases/download/nixos-25.05/nixos-kexec-installer-noninteractive-x86_64-linux.tar.gz
nix run nixpkgs#nixos-anywhere -- -f .#$Machine --phases disko --disko-mode format root@$IP
nix run nixpkgs#nixos-anywhere -- -f .#$Machine --phases disko --disko-mode mount root@$IP
nix run nixpkgs#nixos-anywhere -- -f .#$Machine --phases install root@$IP
# Check everything ok, then *move critical files to `/mnt/persistent`*, see above
# Finally reboot
nix run nixpkgs#nixos-anywhere -- -f .#$Machine --phases reboot root@$IP
# After reboot, enroll the tpm key
systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-partlabel/disk-main-root
```

_If meet error when formatting, try `sgdisk --zap-all /dev/<disk>`; For luks wipe the fs header
`sudo wipefs -a /dev/disk/by-partlabel/xxx`_

## Tips

TODO: move to my personal notebook

### Updating the system

```bash
just up
just <host nickname>
```

### Remote deployment

```bash
deploy [-s] --targets \
  /home/proteus/nixos_configs_flake#Proteus-NUC \
  /home/proteus/nixos_configs_flake#Proteus-Desktop \
  /home/proteus/nixos_configs_flake#Proteus-NixOS-{0..5} \
-- --show-trace --verbose
```

### Quick Debug

Use the first machine as-is:

```bash
nix-repl> (builtins.head _DEBUG.nixos_systems.x86_64-linux._DEBUG.machines)._DEBUG.const.networking.hostAddrs.Proteus-NUC
```

Or find the specific machine:

```bash
nix-repl> (builtins.elemAt _DEBUG.nixos_systems.x86_64-linux._DEBUG.machines 1)._DEBUG.name
"Proteus-NUC"
```

#### Home Manager topoSort

Visualize the relationship on activation scripts:

```bash
nix eval --impure --raw --expr '
let
  flake = builtins.getFlake (toString ./.);
  topoSort = flake.inputs.home-manager.lib.hm.dag.topoSort;
  # DAG (directed acyclic graph)
  dag = flake.outputs.nixosConfigurations.Proteus-NUC.config.home-manager.users.proteus.home.activation;
  # Find all activation script before of a specific script
  effective =
    let
      before_of = name: builtins.filter (m: builtins.elem name dag.${m}.after) (builtins.attrNames dag);
    in
    name: dag.${name}.after ++ before_of name;
  sorted = (topoSort dag).result;
  fmt =
    i:
    let
      e = builtins.elemAt sorted i;
      name = e.name;
      deps = effective name;
    in
    "${toString (i + 1)}. ${name}  <-  ${if deps == [ ] then "(root)" else builtins.concatStringsSep ", " deps}";
in
builtins.concatStringsSep "\n" (builtins.genList fmt (builtins.length sorted))
'
```

## References

- [NixOS](https://nixos.org/)
- [ZFS - Official NixOS Wiki](https://wiki.nixos.org/wiki/ZFS)
- [Disko](https://github.com/nix-community/disko)
- [nixos-anywhere](https://github.com/nix-community/nixos-anywhere)
- [impermanence](https://github.com/nix-community/impermanence)
- [deploy-rs](https://github.com/serokell/deploy-rs)
- [sing-box](https://github.com/SagerNet/sing-box)
- [Graham Christensen's "Erase Your Darlings"](https://grahamc.com/blog/erase-your-darlings)

## Acknowledgments

Inspired by:

- [NixOS & Flakes Book](https://nixos-and-flakes.thiscute.world/)
- [ryan4yin/nix-config](https://github.com/ryan4yin/nix-config)

ASCII Logo:

```plaintext
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣠⣿⣿⣿⣦⠀⠀⠀⠀⠀⠀⠀⠀⠘⣿⣿⣿⣿⣿⣿⣆⠀⠀⠀⠀⠀⢀⣼⣿⣿⣿⣆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠐⣿⣿⣿⣿⣿⣷⡀⠀⠀⠀⠀⠀⠀⠀⠈⢿⣿⣿⣿⣿⣿⣦⠀⠀⠀⢠⣾⣿⣿⣿⣿⣿⠇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢿⡿⢀⠹⣿⣷⡄⠀⠀⠀⠀⠀⠀⠀⠈⢻⣿⣿⣿⣿⣿⣧⡀⣠⣿⣿⣿⣿⣿⣿⠋⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡄⠈⠇⣼⣆⢻⡇⢬⡀⠀⠀⠀⠀⠀⠀⠀⠀⠻⠂⣼⡆⢿⣿⣷⣿⣿⣿⣿⣿⡿⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣀⣀⡀⢺⠷⢀⣀⠛⡏⣠⣇⠘⢻⡁⣀⣀⣀⠀⣴⡶⢿⣿⠿⣶⣦⣄⠳⣶⣶⣮⣭⡛⠿⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⣠⣷⣿⣿⢁⡇⣼⣾⣿⠀⡇⢹⣿⣿⡆⢳⡘⣿⣿⠀⣿⡾⢛⢉⣤⣤⣤⣍⡓⢌⠻⣿⣿⣿⣦⡀⠀⠀⠀⠀⠀⠀⢠⣆⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⣰⣿⣿⣿⣿⢸⡇⣿⣿⣿⠀⣧⢸⣿⣿⣷⢸⡇⢹⣿⣧⡙⣨⡹⣿⣿⣿⣿⣯⣝⢮⢳⡽⣿⣿⣿⡿⠄⠀⠀⠀⠀⣰⣿⣿⣆⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠈⠉⠉⠉⠉⠉⠘⣧⡈⠉⠉⡁⣿⢈⣉⠉⢁⣼⠇⠈⠉⠉⢱⡿⢳⣿⢟⣵⣶⣶⡹⢸⠀⣷⣾⣿⢁⣶⣶⣶⣶⠃⣴⣿⣿⣿⣿⣧⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠻⠷⢶⣶⣿⣶⠶⢾⠛⠁⡀⠀⣰⣾⣮⠡⣇⣿⣿⣿⠿⢧⡞⢸⣿⣿⣿⣜⠻⠿⠟⢋⣼⣿⣿⣿⣿⣿⠋⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⣾⣷⣶⢸⡇⣿⠏⠀⠀⠉⠲⣄⢴⣶⣶⣎⠋⣿⣿⡇⢡⣿⡇⣿⣿⣿⣿⣿⣿⠇⢀⣾⣿⣿⣿⣿⡿⠃⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣠⣿⣿⣿⣿⣸⡇⠋⠀⠀⠀⠀⠀⠈⠳⣿⣷⣼⣿⣦⣭⡛⢛⢿⢸⣿⣿⣿⡿⢟⡉⢠⣿⣿⣿⣿⣿⡿⠁⠀⠀⠀⠀⠀⠀⠀⠀
⠀⣴⣶⣶⣶⣶⣶⣶⣶⣶⣶⣶⣾⣿⣿⣿⣿⣿⡇⣇⠀⠀⠀⠀⠀⠀⠀⣸⢠⣭⣉⠉⣽⠎⢔⣢⡾⢸⣿⡇⠁⢶⠏⣰⣿⣿⣿⣿⣿⣿⣷⣶⣶⣶⣶⣶⣶⣶⣆⠀
⢼⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⣥⢋⣤⡀⠀⠀⠀⠀⠀⡻⠈⠻⠟⣃⣠⡖⠁⠀⠀⢸⣿⣇⠀⠀⣴⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡇
⠀⠻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⢀⢚⢠⢘⣿⣦⣀⣀⣤⣶⣯⣿⣷⣾⣿⣿⣿⣷⣄⠀⢸⣿⣿⠆⢸⣿⣿⣿⣿⣿⠿⠿⠿⠿⠿⠿⠿⠿⠿⠿⠿⠏⠀
⠀⠀⠀⠀⠀⠀⠀⠀⢠⣾⣿⣿⣿⣿⣿⠏⣰⣿⡆⢵⡄⢻⣿⣿⣿⣿⣳⣿⣿⣿⣿⡏⣟⢿⣿⣿⣷⣄⠀⢀⣾⣿⣿⣿⣿⡿⠃⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⣠⣿⣿⣿⣿⣿⣿⠋⢴⣿⣿⡇⢸⡇⠌⠻⣿⠿⢳⣿⣿⣿⣿⣿⣷⢻⣦⡝⠻⣿⣿⡆⢻⣿⣿⣿⣿⡿⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⣰⣿⣿⣿⣿⣿⡿⠃⠀⠀⢻⣿⣇⢸⡇⢸⢂⠀⠀⣾⣿⣿⣿⣿⣿⣿⣟⣿⣷⡝⣾⠿⣣⣿⣿⣿⣿⡟⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⢿⣿⣿⣿⣿⡿⠁⠀⠀⠀⠀⠱⣻⢸⣧⢸⣿⣦⠀⢿⣿⣿⣿⣿⣿⣿⣿⢻⣿⣿⣆⢤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⣤⡄⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⢻⣿⣿⡟⠀⠀⠀⠀⠀⠀⠀⠙⠀⣿⠘⣿⡿⢃⣜⣿⣿⣿⣿⣿⣿⡿⣹⣿⣿⣿⢸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠹⠏⠀⠀⠀⠀⠀⠀⠀⠀⣰⠀⣿⠀⣿⠁⣿⣿⣮⡻⣿⣿⡿⣫⣾⣿⣿⣿⡿⣾⡿⢟⣛⣿⣭⣽⣿⡻⣿⣿⣿⣿⣿⠟⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣴⣽⡇⣿⡄⠋⡁⠬⢝⣛⣻⣳⣯⢱⣿⣿⣿⣿⣏⢾⣦⣝⣻⣿⣿⣿⡯⠛⠉⠉⠉⠉⠉⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣼⣿⣿⡇⠻⠃⠈⠔⠚⣈⣋⣭⣅⠀⣀⠘⠛⠿⠿⠿⠀⠰⣶⣶⣶⣾⣿⣷⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣾⣿⣿⣿⣿⡯⠃⠀⠩⣿⣿⣿⣿⣷⢬⠀⠊⠁⠰⠟⠀⠀⠀⠙⣿⣿⣿⣿⣿⣿⣄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠠⣿⣿⣿⣿⣿⡿⠁⠀⠀⠀⠙⡿⣿⣿⣿⣷⣧⡀⠀⠀⠀⠀⠀⠀⠀⠘⢿⣿⣿⣿⣿⣿⡆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⣽⣿⣿⠟⠀⠀⠀⠀⠀⠀⠘⠿⢿⣿⣿⣿⡵⡀⠀⠀⠀⠀⠀⠀⠀⠈⢿⣿⣿⣿⠏⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
```

- [darwin-nix](https://github.com/nix-darwin/nix-darwin)
