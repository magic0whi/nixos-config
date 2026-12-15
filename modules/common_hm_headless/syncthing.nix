{ const, xdgRel, ... }:
{
  imports = [ const.syncthing ];
  # Index database: without it every boot rehashes all folders and loses version history, breeding sync conflicts
  home.persistence."/persistent".directories = [ "${xdgRel.stateHome}/syncthing" ];
  networking.firewall = {
    allowedTCPPorts = [ 22000 ];
    allowedUDPPorts = [
      21027 # Syncthing discovery broadcasts on IPv4 and multicasts on IPv6
      22000
    ];
  };
}
