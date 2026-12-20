{inputs, pkgs, ...}: let
  rag = inputs.rag.packages.${pkgs.stdenv.hostPlatform.system}.default;
  port = 7070;
  data = "/home/evan/.local/share/rag";
  netbird = ''
    export RAG_PRIVATE_IP
    RAG_PRIVATE_IP=$(${pkgs.iproute2}/bin/ip -j -4 addr show wt0 | ${pkgs.jq}/bin/jq -er '
      [.[].addr_info[] | select(.scope == "global").local]
      | if length == 1 then .[0] else error("Expected one NetBird IPv4 address") end')
  '';
  backendPort = "18080";
  proxyConfig = pkgs.writeText "rag.Caddyfile" ''
    {
      admin off
      auto_https disable_redirects
      skip_install_trust
      servers {
        protocols h1 h2
      }
    }

    https://{$RAG_PRIVATE_IP}:${toString port} {
      bind {$RAG_PRIVATE_IP}
      tls internal
      reverse_proxy 127.0.0.1:${backendPort}
    }
  '';
  service = {
    UMask = "0077";
    Restart = "always";
    RestartSec = 15;
    NoNewPrivileges = true;
    ProtectSystem = "strict";
    PrivateTmp = true;
  };
in {
  networking.firewall.interfaces.wt0.allowedTCPPorts = [port];

  # Starting an active unit is a no-op. A late NetBird connection can
  # delay the first successful bind without spawning duplicate processes.
  services.cron = {
    enable = true;
    systemCronJobs = [
      "* * * * * root ${pkgs.systemd}/bin/systemctl --no-block start rag.service rag-https.service"
    ];
  };

  systemd.services.rag = {
    description = "Rag shared in-memory workbook";
    after = ["netbird.service"];
    environment = {
      PORT = backendPort;
      RAG_DIRECT = "1";
    };
    script = ''
      ${netbird}
      export RAG_ORIGIN="https://$RAG_PRIVATE_IP:${toString port}"
      exec ${rag}/bin/rag
    '';
    serviceConfig = service // {
      DynamicUser = true;
    };
  };

  # Keep the same CA as ~/scratch/run-rag without putting keys in the store.
  systemd.tmpfiles.rules = ["d ${data} 0700 evan users -"];
  systemd.services.rag-https = {
    description = "Rag HTTPS on NetBird";
    after = ["netbird.service" "rag.service"];
    environment = {
      XDG_DATA_HOME = data;
      XDG_CONFIG_HOME = "/var/lib/rag-https/config";
    };
    script = ''
      ${netbird}
      exec ${pkgs.caddy}/bin/caddy run --adapter caddyfile --config ${proxyConfig}
    '';
    serviceConfig = service // {
      User = "evan";
      StateDirectory = "rag-https";
      StateDirectoryMode = "0700";
      ProtectHome = "tmpfs";
      BindPaths = [data];
      ReadWritePaths = [data];
    };
  };
}
