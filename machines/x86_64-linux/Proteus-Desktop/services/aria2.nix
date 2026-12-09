# NOTE: Port 6800 is no longer exposed, use `:443` directly in AriaNg
{
  mySecrets,
  config,
  const,
  lib,
  pkgs,
  ...
}:
let
  mount_path = const.storage2Path;
  hostname = config.networking.hostName;

  cfg = config.services.aria2.settings;
  rpc_port = 6800;

  mk_aria2-cleanup =
    action:
    pkgs.writeShellScript "aria2-cleanup-${action}" ''
      exec ${
        pkgs.python3.withPackages (ps: [ (ps.aria2p.override { withTui = false; }) ])
      }/bin/python ${./_aria2_cleanup.py} \
        --rpc-port ${toString rpc_port} \
        --secret-file "''${CREDENTIALS_DIRECTORY:?CREDENTIALS_DIRECTORY is not set}/rpcSecretFile" \
        ${action} \
        "$@"
    '';
in
{
  vars.hostAddrs.${hostname}.easytier.subdomains = {
    A = [ "aria2" ];
    AAAA = [ "aria2" ];
  };
  systemd.services.aria2.unitConfig.RequiresMountsFor = [ mount_path ];
  sops.secrets.aria2_rpc_secret = {
    sopsFile = mySecrets + "/${hostname}/aria2.sops.yaml";
    restartUnits = [ "aria2.service" ];
  };

  systemd.tmpfiles.settings."10-aria2-change-group".${cfg.dir}.z.group = "storage";

  systemd.services.aria2.serviceConfig.Group = lib.mkForce "storage";

  networking.firewall = {
    allowedTCPPortRanges = cfg.listen-port;
    allowedUDPPortRanges = cfg.listen-port;
  };

  services.aria2 = {
    enable = true;
    rpcSecretFile = config.sops.secrets.aria2_rpc_secret.path;
    settings =
      let
        sb_enabled = config.services.sing-box.enable;
      in
      lib.mkMerge [
        {
          dir = "${mount_path}/aria2";
          disk-cache = "2048M";
          file-allocation = "falloc";
          no-file-allocation-limit = "64M";
          continue = true;
          always-resume = false;
          max-resume-failure-tries = 1;
          remote-time = true; # Keep file timestamp from remote
          input-file = "${mount_path}/aria2/aria2.session";
          save-session = "${mount_path}/aria2/aria2.session";
          save-session-interval = 1;
          auto-save-interval = 30;
          # Keep .aria even after download, so entries persist between restarts
          # force-save = true;
          max-file-not-found = 10;
          max-tries = 0;
          retry-wait = 10;
          connect-timeout = 10;
          timeout = 10;
          max-concurrent-downloads = 10;
          max-connection-per-server = 16;
          split = 16;
          min-split-size = "16M";
          piece-length = "1M"; # All splits occur at multiple of this length.
          allow-piece-length-change = true;
          lowest-speed-limit = 0;
          max-overall-download-limit = 0;
          max-download-limit = 0;
          disable-ipv6 = false;
          http-accept-gzip = true;
          reuse-uri = false;
          no-netrc = true;
          allow-overwrite = false;
          auto-file-renaming = true;
          content-disposition-default-utf8 = true;
          min-tls-version = "TLSv1.2";

          ## BT/PT
          listen-port = lib.singleton {
            from = 6888;
            to = 6888;
          }; # BT listen (TCP)
          dht-listen-port = 6888; # DHT listen (UDP)
          enable-dht = true;
          enable-dht6 = true;
          # bt-external-ip= # This is critical to use DHT in a private network.
          dht-file-path = "${mount_path}/aria2/dht.dat";
          dht-file-path6 = "${mount_path}/aria2/dht6.dat";
          dht-entry-point = "dht.transmissionbt.com:6881";
          dht-entry-point6 = "dht.transmissionbt.com:6881";
          bt-enable-lpd = true; # Local Peer Discovery
          #bt-lpd-interface =
          enable-peer-exchange = true;
          bt-max-peers = 64;
          bt-request-peer-speed-limit = "10M"; # Increase connection if lower this speed
          max-overall-upload-limit = "40M";
          max-upload-limit = 0;
          seed-ratio = 2.0;
          # seed-time = 114514;
          bt-hash-check-seed = true;
          bt-seed-unverified = false;
          bt-tracker-connect-timeout = 10;
          bt-tracker-timeout = 10;
          #bt-tracker-interval = 0;
          bt-prioritize-piece = "head=32M,tail=32M";
          rpc-save-upload-metadata = true;
          follow-torrent = true;
          pause-metadata = false; # This will create a correspondent download task and pause while RPC is enabled.
          bt-save-metadata = true;
          bt-load-saved-metadata = true;
          bt-remove-unselected-file = true;
          bt-force-encryption = true; # implies bt-require-crypto = true and bt-min-crypto-level = "arc4"
          bt-detach-seed-only = true;

          ## Event hooks ##
          # aria2 passes GID, file count and the first file path to the hook.
          on-download-complete = "${mk_aria2-cleanup "complete"}";
          on-download-error = "${mk_aria2-cleanup "error"}";
          on-download-stop = "${mk_aria2-cleanup "stop"}";

          user-agent = "Mozilla/5.0 (X11; Linux x86_64; rv:124.0) Gecko/20100101 Firefox/124.0";
          #peer-agent=Deluge 1.3.15
          #peer-id-prefix=-DE13F0-

          enable-rpc = true;
          rpc-allow-origin-all = true;
          # rpc-listen-all = true; # We use Traefik so comment it
          rpc-listen-port = rpc_port;
          rpc-max-request-size = "256M";
          # rpc-secure = true;
          #event-poll=select
          #interface=
          # multiple-interface=optun,macvtap0,yggdrasil # If --interface is used, this option will be ignored.

          #log=
          log-level = "warn";
          console-log-level = "notice";
          quiet = false; # Whether disable console log
          summary-interval = 0;
          show-console-readout = false;

          ## BitTorrent trackers ##
          bt-tracker = "http://1337.abcvg.info:80/announce,http://207.241.226.111:6969/announce,http://207.241.231.226:6969/announce,http://46.17.46.112:8080/announce,http://49.12.76.8:8080/announce,http://[2a00:b700:1::3:1dc]:8080/announce,http://[2a01:4f8:c012:8025::1]:8080/announce,http://[2a04:ac00:1:3dd8::1:2710]:2710/announce,http://aboutbeautifulgallopinghorsesinthegreenpasture.online:80/announce,http://bt.okmp3.ru:2710/announce,http://bvarf.tracker.sh:2086/announce,http://ch3oh.ru:6969/announce,http://ipv6.rer.lol:6969/announce,http://nyaa.tracker.wf:7777/announce,http://open.acgnxtracker.com:80/announce,http://open.tracker.ink:6969/announce,http://retracker.hotplug.ru:2710/announce,http://t.acg.rip:6699/announce,http://t.overflow.biz:6969/announce,http://tk.greedland.net:80/announce,http://torrentsmd.com:8080/announce,http://tracker.bt4g.com:2095/announce,http://tracker.edkj.club:6969/announce,http://tracker.electro-torrent.pl:80/announce,http://tracker.files.fm:6969/announce,http://tracker.gbitt.info:80/announce,http://tracker.ipv6tracker.org:80/announce,http://tracker.ipv6tracker.ru:80/announce,http://tracker.mywaifu.best:6969/announce,http://tracker.netmap.top:6969/announce,http://tracker.opentrackr.org:1337/announce,http://tracker.qu.ax:6969/announce,http://tracker.renfei.net:8080/announce,http://tracker2.itzmx.com:6961/announce,http://tracker3.itzmx.com:6961/announce,http://tracker4.itzmx.com:2710/announce,http://wepzone.net:6969/announce,http://www.all4nothin.net:80/announce.php,http://www.peckservers.com:9000/announce,http://www.wareztorrent.com:80/announce,https://1337.abcvg.info:443/announce,https://t1.hloli.org:443/announce,https://tr.burnabyhighstar.com:443/announce,https://tr.qfruiti.com:443/announce,https://track3r.site:443/announce,https://tracker.cloudit.top:443/announce,https://tracker.gbitt.info:443/announce,https://tracker.gcrreen.xyz:443/announce,https://tracker.imgoingto.icu:443/announce,https://tracker.ipfsscan.io:443/announce,https://tracker.kuroy.me:443/announce,https://tracker.lilithraws.org:443/announce,https://tracker.loligirl.cn:443/announce,https://tracker.renfei.net:443/announce,https://tracker.tamersunion.org:443/announce,https://tracker.yemekyedim.com:443/announce,https://tracker1.520.jp:443/announce,https://trackers.mlsub.net:443/announce,https://yolo.liberbear.com:443/announce,udp://1c.premierzal.ru:6969/announce,udp://207.241.226.111:6969/announce,udp://207.241.231.226:6969/announce,udp://46.17.46.112:8080/announce,udp://49.12.76.8:8080/announce,udp://52.58.128.163:6969/announce,udp://6ahddutb1ucc3cp.ru:6969/announce,udp://91.216.110.52:451/announce,udp://[2a00:b700:1::3:1dc]:8080/announce,udp://[2a01:4f8:c012:8025::1]:8080/announce,udp://[2a03:7220:8083:cd00::1]:451/announce,udp://[2a04:ac00:1:3dd8::1:2710]:2710/announce,udp://[2a0f:e586:f:f::81]:6969/announce,udp://aarsen.me:6969/announce,udp://aegir.sexy:6969/announce,udp://amigacity.xyz:6969/announce,udp://black-bird.ynh.fr:6969/announce,udp://bt.ktrackers.com:6666/announce,udp://bt1.archive.org:6969/announce,udp://bt2.archive.org:6969/announce,udp://btt.service.gongt.me:43079/announce,udp://bubu.mapfactor.com:6969/announce,udp://concen.org:6969/announce,udp://d40969.acod.regrucolo.ru:6969/announce,udp://ec2-18-191-163-220.us-east-2.compute.amazonaws.com:6969/announce,udp://epider.me:6969/announce,udp://evan.im:6969/announce,udp://exodus.desync.com:6969/announce,udp://fh2.cmp-gaming.com:6969/announce,udp://free.publictracker.xyz:6969/announce,udp://ipv4.rer.lol:2710/announce,udp://ipv6.fuuuuuck.com:6969/announce,udp://jutone.com:6969/announce,udp://martin-gebhardt.eu:25/announce,udp://moonburrow.club:6969/announce,udp://movies.zsw.ca:6969/announce,udp://new-line.net:6969/announce,udp://ns1.monolithindustries.com:6969/announce,udp://odd-hd.fr:6969/announce,udp://oh.fuuuuuck.com:6969/announce,udp://open.demonii.com:1337/announce,udp://open.demonoid.ch:6969/announce,udp://open.publictracker.xyz:6969/announce,udp://open.stealth.si:80/announce,udp://open.tracker.ink:6969/announce,udp://open.u-p.pw:6969/announce,udp://open.xxtor.com:3074/announce,udp://opentor.org:2710/announce,udp://opentracker.io:6969/announce,udp://p2p.publictracker.xyz:6969/announce,udp://p4p.arenabg.com:1337/announce,udp://public.demonoid.ch:6969/announce,udp://public.publictracker.xyz:6969/announce,udp://public.tracker.vraphim.com:6969/announce,udp://retracker.hotplug.ru:2710/announce,udp://retracker.lanta.me:2710/announce,udp://retracker01-msk-virt.corbina.net:80/announce,udp://run-2.publictracker.xyz:6969/announce,udp://run.publictracker.xyz:6969/announce,udp://ryjer.com:6969/announce,udp://seedpeer.net:6969/announce,udp://su-data.com:6969/announce,udp://tamas3.ynh.fr:6969/announce,udp://tk1.trackerservers.com:8080/announce,udp://torrents.artixlinux.org:6969/announce,udp://tracker-udp.gbitt.info:80/announce,udp://tracker.0x7c0.com:6969/announce,udp://tracker.anima.nz:6969/announce,udp://tracker.bittor.pw:1337/announce,udp://tracker.cyberia.is:6969/announce,udp://tracker.ddunlimited.net:6969/announce,udp://tracker.dler.com:6969/announce,udp://tracker.dler.org:6969/announce,udp://tracker.edkj.club:6969/announce,udp://tracker.farted.net:6969/announce,udp://tracker.filemail.com:6969/announce,udp://tracker.fnix.net:6969/announce,udp://tracker.jamesthebard.net:6969/announce,udp://tracker.moeking.me:6969/announce,udp://tracker.opentrackr.org:1337/announce,udp://tracker.picotorrent.one:6969/announce,udp://tracker.publictracker.xyz:6969/announce,udp://tracker.qu.ax:6969/announce,udp://tracker.skyts.net:6969/announce,udp://tracker.srv00.com:6969/announce,udp://tracker.t-rb.org:6969/announce,udp://tracker.theoks.net:6969/announce,udp://tracker.therarbg.com:6969/announce,udp://tracker.therarbg.to:6969/announce,udp://tracker.tiny-vps.com:6969/announce,udp://tracker.torrent.eu.org:451/announce,udp://tracker.torrust-demo.com:6969/announce,udp://tracker.tryhackx.org:6969/announce,udp://tracker.vds.nz:6969/announce,udp://tracker1.myporn.club:9337/announce,udp://tracker2.dler.com:80/announce,udp://tracker2.dler.org:80/announce,udp://tracker2.itzmx.com:6961/announce,udp://tracker3.itzmx.com:6961/announce,udp://tracker4.itzmx.com:2710/announce,udp://ttk2.nbaonlineservice.com:6969/announce,udp://u4.trakx.crim.ist:1337/announce,udp://u6.trakx.crim.ist:1337/announce,udp://wepzone.net:6969/announce,udp://www.torrent.eu.org:451/announce,wss://tracker.openwebtorrent.com:443/announce";
        }
        (lib.mkIf sb_enabled {
          async-dns = true;
          async-dns-server = "223.5.5.5,119.29.29.29";
        })
      ];
  };

  services.traefik.dynamicConfigOptions.http = {
    routers.aria2-rpc = {
      rule = "Host(`aria2.${const.domain}`)";
      entryPoints = [ "websecure" ];
      service = "aria2-rpc";
      tls = { };
    };
    # Even though it's WebSockets, we define it as http://
    services.aria2-rpc.loadBalancer.servers = lib.singleton {
      url = "http://127.0.0.1:${toString rpc_port}";
    };
  };
}
