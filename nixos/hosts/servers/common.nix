# Shared config for all servers: a function of the server name (a folder in
# this directory) returning a NixOS module. Used by ./default.nix.
name: {...}: let
  dir = ./. + "/${name}";
in {
  imports =
    [
      (dir + "/hardware-configuration.nix")
      ../../modules/common.nix
      # ../../modules/nvidia.nix
      ../../modules/users/lloyd.nix
      ../../modules/portainer.nix
    ]
    # lec is Lloyd's private secrets repo; crivan (evan's) doesn't use it.
    ++ builtins.filter (_: name != "crivan") [../../modules/secrets.nix]
    ++ builtins.filter builtins.pathExists [(dir + "/default.nix")];

  system.stateVersion = "24.11";
  networking.hostName = "server-${name}";

  # Bootloader is per machine: set it in ./<name>/default.nix

  nix.settings.trusted-users = [
    "root"
    "lloyd"
  ];

  # Start systemd services even without logging in.
  users.users.lloyd.linger = true;

  services.openssh = {
    enable = true;
    ports = [143];
    settings = {
      UseDns = true;
      # key-only login: both must be off, keyboard-interactive is a password prompt via PAM
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  virtualisation.podman.enable = false;

  virtualisation.docker = {
    enable = true;

    daemon.settings = {
      dns = [
        "1.1.1.1"
        "8.8.8.8"
      ];
    };
  };

  # Let containers reach this host's own IPs (LAN or NetBird) on published
  # ports. Docker answers those through the host, so they hit the host
  # firewall; trust Docker's default bridge and compose networks (br-*).
  networking.firewall.trustedInterfaces = ["docker0" "br-+"];

  virtualisation.oci-containers.backend = "docker";
  # lloyd is not in the docker group: it is as good as root, and would let
  # anything running as lloyd (agents included) read every secret. Docker
  # goes through sudo instead (lost does that itself).

  # make persistent dirs for volumes
  # systemd.tmpfiles.rules = [
  #   "d /var/lib/nginx-proxy-manager 0755 root root - -"
  #   "d /var/lib/nginx-proxy-manager/data 0755 root root - -"
  #   "d /var/lib/nginx-proxy-manager/letsencrypt 0755 root root - -"
  # ];

  # run NPM as a declarative OCI container
  # virtualisation.oci-containers.containers.nginx-proxy-manager = {
  #   image = "jc21/nginx-proxy-manager:latest";
  #   ports = ["80:80" "81:81" "443:443" "25580:25580"];
  #   autoRemoveOnStop = false;
  #   volumes = [
  #     "/var/lib/nginx-proxy-manager/data:/data"
  #     "/var/lib/nginx-proxy-manager/letsencrypt:/etc/letsencrypt"
  #   ];
  #   extraOptions = ["--restart=unless-stopped"];
  # };

  networking.firewall.allowedTCPPorts = [443 2020 80 81 5173 7070 25580];
  programs.zsh.enable = true;
}
