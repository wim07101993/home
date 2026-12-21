{ config, pkgs, ... }:

{
  imports = [
    ./disko.nix
    ./hardware.nix
    ../../modules/base.nix
    ../../modules/auto-update.nix
    ../../modules/docker.nix
    ../../modules/tailscale.nix
    ../../modules/clamav.nix
  ];

  networking.hostName = "plop";

  networking.useDHCP = false;
  networking.interfaces.eno1.useDHCP = true;

  # mDNS, for the Matter server: it runs with host networking, so the answers
  # to its device discovery arrive through this firewall, sent to the multicast
  # address rather than as replies the firewall can match to a query.
  networking.firewall.interfaces.eno1.allowedUDPPorts = [
    5353
    5683 # home-assistant coiot
  ];

  # The same server's websocket, for Home Assistant. Host networking makes it a
  # service on plop itself, so Home Assistant's container reaches it on INPUT.
  # Only from its network: the bridge name is pinned in OpenTofu's
  # home-assistant module. The websocket has no authentication.
  networking.firewall.interfaces.br-homeassist.allowedTCPPorts = [ 5580 ];

  # Home Assistant talks to devices on the LAN. See docker.nix.
  homelab.containers.mayReachLan = true;

  # AdGuard Home, OpenTofu's adguard-home module, is the resolver the router
  # hands out, plop included. See docker.nix.
  homelab.containers.mayReachPublishedDns = true;

  # What plop's containers may reach on the tailnet. See docker.nix.
  homelab.containers.reachableOnTailnet = [
    # backrest: the Storage Box through bumba's proxy
    { address = "100.104.241.49"; port = 2223; }
    # backrest: samson's rest-server
    { address = "100.71.248.106"; port = 8000; }
  ];

  # The Zigbee/Thread radio: a Nabu Casa SkyConnect on the CP210x UART bridge.
  # OpenTofu's home-assistant module passes /dev/ttyUSB0 into the container by
  # that literal path, so the symlink below is a safety net rather than the thing
  # in use -- ttyUSB0 is allocated in probe order and only happens to be stable
  # because this is the one USB serial device on the machine. Pointing tofu at
  # /dev/zigbee instead is the real fix, and it is a tofu change.
  #
  # Owned by 165536 because that is root inside Home Assistant's remapped user
  # namespace; a root-owned node shows up there as nobody and does not open.
  # chown rather than OWNER=, which only takes a user name and no user has that
  # uid.
  services.udev.extraRules = ''
    SUBSYSTEM=="tty", ATTRS{idVendor}=="10c4", ATTRS{idProduct}=="ea60", SYMLINK+="zigbee", RUN+="${pkgs.coreutils}/bin/chown 165536 $devnode"
  '';

  systemd.tmpfiles.rules = [
    # home-assistant runs remapped: its   root is 165536 on this host.
    # matterjs-server runs with userns_mode = "host", as the matter account below.
    "d /docker-volumes/homeassistant 0755 root root -"
    "d /docker-volumes/homeassistant/config 0755 165536 165536 -"
    "Z /docker-volumes/homeassistant/config - 165536 165536 -"
    "d /docker-volumes/homeassistant/matterjs-server 0755 matter matter -"
    "Z /docker-volumes/homeassistant/matterjs-server - matter matter -"

    # adguard-home runs remapped too, as 65532: 231068 on this host. Without
    # CAP_DAC_OVERRIDE, so it must own what it writes.
    "d /docker-volumes/adguard-home 0755 root root -"
    "d /docker-volumes/adguard-home/conf 0700 231068 231068 -"
    "Z /docker-volumes/adguard-home/conf - 231068 231068 -"
    "d /docker-volumes/adguard-home/work 0700 231068 231068 -"
    "Z /docker-volumes/adguard-home/work - 231068 231068 -"

    # forgejo runs remapped too, as the rootless image's 1000: 166536 on this
    # host.
    "d /docker-volumes/forgejo 0700 166536 166536 -"
    "Z /docker-volumes/forgejo - 166536 166536 -"

    # arcane runs as the arcane account below, with host ids. Its projects get
    # no `Z`: the stacks in them write there as other users.
    "d /docker-volumes/arcane 0755 root root -"
    "d /docker-volumes/arcane/data 0700 arcane arcane -"
    "Z /docker-volumes/arcane/data - arcane arcane -"
    "d /docker-volumes/arcane/projects 0755 arcane arcane -"

    # backrest runs as the host's root (userns_mode = "host"). Docker refuses
    # to start it while these are missing.
    "d /docker-volumes/backrest 0755 root root -"
    "d /docker-volumes/backrest/data 0700 root root -"
    "d /docker-volumes/backrest/cache 0700 root root -"

    # postgres, for banki, runs remapped as the image's postgres, uid 70: 165606
    # on this host. Its entrypoint has no CAP_CHOWN, so the data directory must
    # be its own already.
    "d /docker-volumes/db 0755 root root -"
    "d /docker-volumes/db/data 0700 165606 165606 -"
  ];

  # Forgejo Actions, for the daily tofu apply (.forgejo/workflows/tofu-apply.yml).
  # On the host and not in a container: tofu needs the tailnet, which docker.nix
  # closes to containers. Jobs run as the service's DynamicUser.
  #
  # Registered by forgejo-runner-register below, scoped to the mirror.
  services.forgejo-runner.instances.plop = {
    enable = true;
    settings = {
      runner.labels = [ "native:host" ];
      server.connections.forgejo = {
        url = "http://100.117.36.52:3001/";
        uuid = "63323865-6234-6666-6337-356535316337";
      };
    };
    secrets.server.connections.forgejo.token_url = "/var/lib/forgejo-runner-register/token";
    hostPackages = with pkgs; [
      bash
      coreutils
      curl
      gawk
      gnugrep
      gnused
      gnutar
      gzip
      jq
      nodejs
      openssh
      unzip
    ];
  };

  # The runner's secret is 40 hex characters. The first 16 name the runner:
  # hex-encoded, they are the uuid above. The other 24 are generated here once
  # and never leave plop. Registering is idempotent, so it runs before every
  # start of the runner. It needs tofu's forgejo container, and retries until
  # that is up.
  #
  # The runner declares its labels to Forgejo only when it starts. If it
  # started while this was still retrying, that declaration failed and no job
  # matches it (2026-12-11, the first deploy), so a runner that is already up
  # is restarted once this succeeds. --no-block: the restart waits for this
  # unit to finish, so waiting for the restart here deadlocks (it hung a
  # switch on 2026-12-11).
  systemd.services.forgejo-runner-register = {
    description = "Register plop's Forgejo runner with the forgejo container";
    wantedBy = [ "forgejo-runner-plop.service" ];
    before = [ "forgejo-runner-plop.service" ];
    requires = [ "docker.service" ];
    after = [ "docker.service" ];
    path = [ config.virtualisation.docker.package pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "forgejo-runner-register";
      StateDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = 30;
    };
    script = ''
      token=/var/lib/forgejo-runner-register/token
      if [ ! -s "$token" ]; then
        umask 077
        printf 'c28eb4ffc75e51c7%s' "$(head -c12 /dev/urandom | od -An -tx1 | tr -d ' \n')" > "$token.new"
        mv "$token.new" "$token"
      fi
      docker exec -i forgejo forgejo forgejo-cli actions register \
        --name plop --scope wim/home --keep-labels --secret-stdin < "$token"
      systemctl --no-block try-restart forgejo-runner-plop.service
    '';
  };

  # tofu's matterjs-server runs as this account instead of the image's uid
  # 1000, which is wim here.
  users.users.matter = {
    isSystemUser = true;
    uid = 950;
    group = "matter";
  };
  users.groups.matter.gid = 950;

  # tofu's arcane runs as this account, with the docker group added to reach
  # the socket.
  users.users.arcane = {
    isSystemUser = true;
    uid = 951;
    group = "arcane";
  };
  users.groups.arcane.gid = 951;

  system.stateVersion = "26.05";
}
