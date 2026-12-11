{ lib, pkgs, ... }:

{
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    trusted-users = [ "root" "@wheel" ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  time.timeZone = "Etc/UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  users.users.wim = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAQmx9cM9f22KlG3CUbS4jh1/ZaEZTj4LsyV7gCP8TOQ framework"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFYGGYC2DXgPCHbL9538uFbqM+VcTF9XFNVBtkQuwgQN tux"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEmgQGxhIEGLIjkElK585yRKV+MlSFKhmHramOlzJC65 soundbox"

      # The daily tofu apply (.forgejo/workflows/tofu-apply.yml), for the
      # docker provider. Docker is root, so this key is too; it is only good
      # from plop's tailnet address. The private half is a Forgejo secret.
      ''restrict,from="100.117.36.52" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFOus9s7RaOL+yffSkTYsgUaE1vryqu8S6O6FSMIMBTP forgejo-runner@plop''
    ];
  };

  security.sudo.wheelNeedsPassword = false;

  # Published container ports are DNAT'd and traverse FORWARD, not INPUT, so
  # this does not touch them. It only guards services on the host itself.
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
    trustedInterfaces = [ "tailscale0" ];
  };

  environment.systemPackages = with pkgs; [
    git
    neovim
    btop
    rsync
    tldr
    tmux
    lazydocker
    jq
  ];

  boot.loader.grub.enable = true;
}
