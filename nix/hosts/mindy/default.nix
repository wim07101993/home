{ pkgs, ... }:

{
  imports = [
    ./disko.nix
    ../../modules/base.nix
    ../../modules/auto-update.nix
    ../../modules/hetzner.nix
    ../../modules/docker.nix
    ../../modules/tailscale.nix
    ../../modules/clamav.nix
  ];

  networking.hostName = "mindy";

  networking.interfaces.eth0.ipv6.addresses = [{
    address = "2a01:4f8:c012:a6f3::1";
    prefixLength = 64;
  }];

  # The Hetzner volume, by its stable device alias rather than by UUID: the alias
  # is derived from the volume id, which OpenTofu owns
  # (module.hetzner.hcloud_volume.data, id 103225027), so it survives a reinstall
  # while a filesystem UUID would have to be rediscovered.
  #
  # NOT in disko on purpose -- see disko.nix.
  fileSystems."/mnt/rafiki" = {
    device = "/dev/disk/by-id/scsi-0HC_Volume_103225027";
    fsType = "ext4";
    options = [ "discard" "defaults" "nofail" "x-systemd.before=docker.service" ];
  };

  # audio-archive lives on samson and is served by filebrowser here. x-systemd
  # options keep a boot from hanging when samson is down, which it is whenever
  # the residential line is.
  fileSystems."/mnt/samson/audio-archive" = {
    device = "100.71.248.106:/nfs-volumes/audio-archive";
    fsType = "nfs";
    options = [
      "nfsvers=4.2"
      "_netdev"
      "x-systemd.automount"
      "x-systemd.mount-timeout=15"
      "hard"
      "timeo=150"
      "retrans=3"
    ];
  };

  # samson's media library, for filebrowser's read-only Media share.
  fileSystems."/mnt/samson/media" = {
    device = "100.71.248.106:/nfs-volumes/media";
    fsType = "nfs";
    options = [
      "ro"
      "nfsvers=4.2"
      "_netdev"
      "x-systemd.automount"
      "x-systemd.mount-timeout=15"
      "hard"
      "timeo=150"
      "retrans=3"
    ];
  };

  homelab.containers.reachableOnTailnet = [
    # backrest: samson's rest-server.
    { address = "100.71.248.106"; port = 8000; }
  ];

  # The server end of the laptops' Unison profiles (modules/live-shows/unison).
  # Without the GUI, which would pull GTK onto a server.
  environment.systemPackages = [ (pkgs.unison.override { enableX11 = false; }) ];

  # tofu's filebrowser runs as this account instead of the image's uid 1000,
  # which is wim here. `Z` re-owns its database on every boot and rebuild, so a
  # restore comes out right.
  users.users.filebrowser = {
    isSystemUser = true;
    uid = 950;
    group = "filebrowser";
  };
  users.groups.filebrowser.gid = 950;

  systemd.tmpfiles.rules = [
    "d /docker-volumes/filebrowser 0755 root root -"
    "d /docker-volumes/filebrowser/config 0750 filebrowser filebrowser -"
    "Z /docker-volumes/filebrowser/config - filebrowser filebrowser -"

    # tofu's kitchen-owl runs as 1000 in the remapped namespace: 166536 here.
    "d /docker-volumes/kitchen-owl 0755 root root -"
    "d /docker-volumes/kitchen-owl/data 0755 166536 166536 -"
    "Z /docker-volumes/kitchen-owl/data - 166536 166536 -"

    # tofu's wishlist runs as 1000 in the remapped namespace: 166536 here.
    "d /docker-volumes/wishlist 0755 root root -"
    "d /docker-volumes/wishlist/data 0755 166536 166536 -"
    "Z /docker-volumes/wishlist/data - 166536 166536 -"
    "d /docker-volumes/wishlist/uploads 0755 166536 166536 -"
    "Z /docker-volumes/wishlist/uploads - 166536 166536 -"
  ];

  system.stateVersion = "26.05";
}
