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
  # The checkout selection lives outside Nix and can be removed to pause Git publication.
  repoFile = "/home/evan/.config/rag/backup-repo";
  outbox = "/var/lib/rag/archive";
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
    description = "Rag shared workbook with encrypted storage";
    after = ["netbird.service"];
    environment = {
      PORT = backendPort;
      RAG_DIRECT = "1";
      RAG_FILE = "/var/lib/rag/workbook.rag";
      RAG_KEY_FILE = "/var/lib/rag-keys/workbook.key";
      RAG_SNAPSHOT_MS = "30000";
      RAG_OUTBOX = outbox;
      RAG_SHARE_OUTBOX = "1";
      RAG_RECOVERY_FILE = "/var/lib/rag-keys/archive.recovery";
    };
    # Generate once at runtime. Never replace a missing key for existing data.
    preStart = ''
      if [ ! -e "$RAG_KEY_FILE" ]; then
        if [ -e "$RAG_FILE" ] || [ -e "$RAG_FILE.log" ]; then
          echo "Restore the Rag key before starting the existing workbook" >&2
          exit 1
        fi
        ${pkgs.openssl}/bin/openssl rand -hex 32 > "$RAG_KEY_FILE.tmp"
        mv "$RAG_KEY_FILE.tmp" "$RAG_KEY_FILE"
        sync -f "$RAG_KEY_FILE"
      fi
      if [ ! -e "$RAG_RECOVERY_FILE" ] && [ ! -d "$RAG_OUTBOX" ]; then
        ${pkgs.openssl}/bin/openssl rand -hex 32 > "$RAG_RECOVERY_FILE.tmp"
        mv "$RAG_RECOVERY_FILE.tmp" "$RAG_RECOVERY_FILE"
        sync -f "$RAG_RECOVERY_FILE"
      fi
    '';
    script = ''
      ${netbird}
      export RAG_ORIGIN="https://$RAG_PRIVATE_IP:${toString port}"
      exec ${rag}/bin/rag
    '';
    serviceConfig = service // {
      DynamicUser = true;
      StateDirectory = ["rag" "rag-keys"];
      StateDirectoryMode = "0700";
      # Let the server finish writes before signalling its snapshot reader.
      KillMode = "mixed";
    };
  };

  # Git runs independently of the server, using the checkout owner's
  # existing Git/SSH setup. Mount only the encrypted outbox, never the keys.
  systemd.services.rag-publish = {
    description = "Publish sealed Rag archive objects";
    wants = ["network-online.target"];
    after = ["network-online.target" "rag.service"];
    unitConfig = {
      ConditionPathExists = repoFile;
      ConditionPathIsDirectory = outbox;
    };
    environment = {
      RAG_OUTBOX = "/run/rag-publish/objects";
      GIT_SSH_COMMAND = "${pkgs.openssh}/bin/ssh -o BatchMode=yes";
    };
    script = ''
      IFS= read -r RAG_BACKUP_REPO < ${repoFile}
      export RAG_BACKUP_REPO
      exec ${rag}/bin/rag-publish
    '';
    serviceConfig = {
      Type = "oneshot";
      User = "evan";
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "full";
      RuntimeDirectory = "rag-publish";
      RuntimeDirectoryMode = "0700";
      BindReadOnlyPaths = ["${outbox}:/run/rag-publish/objects"];
      TimeoutStartSec = "5min";
    };
  };
  systemd.timers.rag-publish = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "minutely";
      AccuracySec = "5s";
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
