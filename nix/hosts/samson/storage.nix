{ lib, pkgs, ... }:

let
  array = "/srv/dev-disk-by-uuid-25d0f3ec-68a9-4ce0-891e-0966088e5300";
in
{
  fileSystems = lib.mkMerge [
    {
      ${array} = {
        device = "/dev/disk/by-uuid/25d0f3ec-68a9-4ce0-891e-0966088e5300";
        fsType = "btrfs";
        options = [ "defaults" "nofail" "x-systemd.before=docker.service" "x-systemd.required-by=docker.service" ];
      };
    }

    {
      "/nfs-volumes/audio-archive" = {
        device = "${array}/audio-archive";
        fsType = "none";
        options = [ "bind" "nofail" ];
        depends = [ array ];
      };
    }

    {
      "/nfs-volumes/media" = {
        device = "${array}/media";
        fsType = "none";
        options = [ "bind" "ro" "nofail" ];
        depends = [ array ];
      };
    }

    {
      # Attached but not mounted at boot, as today.
      "/mnt/backup-14t" = {
        device = "/dev/disk/by-uuid/fbc74530-17f6-4f65-9e40-f4b2537086ca";
        fsType = "btrfs";
        options = [ "noauto" "noatime" "nofail" ];
      };
    }
  ];

  # One client: mindy (100.127.106.121) for filebrowser. Nothing on the LAN mounts anything, so
  # there is no LAN export and no explicit NFSv4 root (fsid=0): nfsd builds one
  # from the exports, so the paths are /nfs-volumes/<name> under v4 too. mindy comes in over
  # tailscale0, which the firewall trusts, so no NFS port is opened.
  services.nfs.server = {
    enable = true;
    exports = ''
      /nfs-volumes/audio-archive 100.127.106.121(fsid=640d5507-9592-4dfe-8709-6d3d0c50ed33,rw,subtree_check)
      /nfs-volumes/media 100.127.106.121(fsid=bace8aa7-5366-4578-aa5e-af1d2babd5de,ro,subtree_check)
    '';
  };

  services.nfs.settings.nfsd.vers3 = false;

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ array ];
  };

  # Snapshots of every share, sent to the 14 TB disk. Ported from OMV's
  # /etc/btrbk/btrbk.conf. Run by hand, as it was -- no timer -- after mounting
  # /mnt/backup-14t: `sudo btrbk run`.
  services.btrbk.instances.btrbk = {
    onCalendar = null;
    settings = {
      transaction_log = "/var/log/btrbk.log";
      timestamp_format = "long";
      stream_buffer = "256m";
      snapshot_dir = "_btrbk_snap";
      snapshot_preserve_min = "18m";
      snapshot_preserve = "36m";
      target_preserve_min = "latest";
      target_preserve = "7d 24m 10y";
      volume.${array} = {
        target = "/mnt/backup-14t";
        subvolume = lib.genAttrs [ "media" "audio-archive" "backups" ] (_: { });
      };
    };
  };

  environment.systemPackages = [ pkgs.mbuffer pkgs.smartmontools ];

  # smartd warns once per problem per start and never retries. Mail went
  # through tofu's smtp-relay container, which is not up yet when smartd
  # starts, so those warnings were lost while smartd logged them as sent.
  # ntfy runs on bumba instead, and curl retries until the network is up.
  # The token is not in the repo: see bumba.tf's samson_ntfy_token output.
  #
  # 184 (End-to-End_Error) fails on its first error and its count never
  # resets: sda's 55, all from one burst around September 2026, would warn on
  # every start. So its failed state is ignored, and a rise in its raw count
  # warns instead, as does one in 199 (UDMA_CRC_Error_Count, the cable).
  # Without -M daily, smartd warns about each kind of problem only once per
  # run, so a second rise would go unreported until it restarts.
  services.smartd = {
    enable = true;
    autodetect = true;
    notifications.mail.enable = false;
    notifications.wall.enable = false;
    defaults.monitored = "-a -i 184 -R 184! -R 199! -M daily -m <nomailer> -M exec ${pkgs.writeShellScript "smartd-ntfy" ''
      set -eu
      token=$(< /etc/ntfy/token)
      ${pkgs.curl}/bin/curl --silent --show-error --fail \
        --retry 10 --retry-delay 30 --retry-all-errors --max-time 20 \
        --header @<(printf 'Authorization: Bearer %s\n' "$token") \
        --header "Title: $SMARTD_SUBJECT" \
        --header "Priority: high" \
        --header "Tags: warning" \
        --data-binary "$SMARTD_DEVICESTRING: $SMARTD_MESSAGE" \
        --output /dev/null \
        https://ntfy.wvl.app/alerts
    ''}";
  };
}
