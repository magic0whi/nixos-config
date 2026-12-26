{
  config,
  lib,
  ...
}:
let
  home_lan_prefixes = [
    "192.168.10."
    "192.168.15."
  ];
  label = config.launchd.daemons.sing-box.serviceConfig.Label;
  plist = "/Library/LaunchDaemons/${label}.plist";
  # Unlike the Apple clients, the CLI never sets the system DNS on macOS, and a
  # DHCP-provided DNS is usually on-link, so it won't enter the TUN, so set the
  # dns to the address after the TUN's `172.31.255.253/30`
  tun_dns = "172.31.255.254";
in
lib.mkIf config.services.sing-box.enable {
  launchd.daemons.sing-box-home-toggle = {
    script = ''
      set -euo pipefail

      AT_HOME=0
      for iface in $(/sbin/ifconfig -l); do
        router_ip=$(/usr/sbin/ipconfig getoption "$iface" router 2>/dev/null) || continue
        case "$router_ip" in
          # e.g. 192.168.10.*|192.168.15.*) AT_HOME=1 ;;
          ${lib.concatMapStringsSep "|" (p: "${p}*") home_lan_prefixes}) AT_HOME=1 ;;
        esac
      done

      # Only write on mismatch, since changing DNS rewrites resolv.conf, which triggers this script again.
      # `empty` clears the static DNS, falling back to the DHCP-provided one
      set_dns() {
        for service in ${lib.escapeShellArgs config.networking.knownNetworkServices}; do
          # `|| continue` required because `set -e`
          current=$(/usr/sbin/networksetup -getdnsservers "$service") || continue
          # e.g. "There aren't any DNS Servers set on Wi-Fi."
          case "$current" in "There aren't any DNS Servers"*) current=empty ;; esac
          if [ "$current" != "$1" ]; then
            echo "$(date): setting DNS of $service to $1"
            /usr/sbin/networksetup -setdnsservers "$service" "$1"
          fi
        done
      }

      # Only point DNS at the TUN while sing-box is loaded
      if /bin/launchctl print system/${label} >/dev/null 2>&1; then loaded=1; else loaded=0; fi
      if [ "$AT_HOME" = 1 ]; then
        set_dns empty
        if [ "$loaded" = 1 ]; then
          echo "$(date): at home, stopping sing-box"
          /bin/launchctl bootout system/${label}
        fi
      else
        if [ "$loaded" = 0 ]; then
          echo "$(date): outside, starting sing-box"
          /bin/launchctl bootstrap system ${plist}
        fi
        set_dns ${tun_dns}
      fi
    '';
    serviceConfig = {
      RunAtLoad = true;
      # Re-run on network changes, poll as a fallback
      WatchPaths = [
        "/var/run/resolv.conf"
        "/Library/Preferences/SystemConfiguration/NetworkInterfaces.plist"
      ];
      StartInterval = 60;
      StandardOutPath = "/Library/Logs/sing-box-home-toggle.log";
      StandardErrorPath = "/Library/Logs/sing-box-home-toggle.log";
    };
  };
}
