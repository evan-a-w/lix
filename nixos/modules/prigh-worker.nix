# prigh-worker.nix
{
  pkgs,
  inputs,
  ...
}: {
  systemd.services.prigh-worker = {
    wantedBy = ["multi-user.target"];
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path =
      [
        pkgs.prigh
        "/run/wrappers"
        "/run/current-system/sw"
        "/etc/profiles/per-user/evan"
      ]
      ++ builtins.attrValues inputs.prigh.agentClis.${pkgs.stdenv.hostPlatform.system}
      ++ [
        "/home/evan/.nix-profile"
        "/home/evan/.local"
      ];
    serviceConfig = {
      User = "evan";
      EnvironmentFile = "/etc/prigh-worker.env"; # PRIGH_TOKEN=...
      Restart = "always";
      RestartSec = 10;
    };
    script = "exec prigh tool-host -connect $PRIGH_HOST:7790 -user $PRIGH_USER -token $PRIGH_TOKEN -cwd /home/evan";
  };
}
