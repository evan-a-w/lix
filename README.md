# lix | nixos config

## Rag on server-crivan

Rag runs at **https://100.87.247.237:7070** using the current NetBird
IPv4 address on `wt0`. Anyone who can reach it can read and edit the
workbook. Restrict TCP 7070 to trusted peers in NetBird. There is no
passphrase or session link. Stopping or restarting Rag clears the workbook.

Build first while the scratch launcher is still serving. Save a snapshot
through Files before stopping the launcher. On this host the tmux session
is on the `prigh` socket. Run the following from this checkout.

```sh
sudo nixos-rebuild build --flake path:.#server-crivan
# After saving the workbook
tmux -L prigh send-keys -t rag C-c
sudo nixos-rebuild switch --flake path:.#server-crivan
sudo systemctl start rag rag-https
systemctl is-active cron rag rag-https
```

Cron requests a start every minute. Systemd supervises both processes and
ignores repeat starts. Caddy binds to the NetBird IP and proxies to Rag
on loopback port 18080. It reuses the scratch launcher's CA. For new
devices, transfer only the public certificate from
`~/.local/share/rag/caddy/pki/authorities/local/root.crt` over a trusted
channel. Verify it before trusting it. A CA can issue certificates for
other sites too.

## Usage

To use the home-manager and nixos configurations provided by Lix, you must ensure that you use the 'path:' setting. For example, `sudo nixos-rebuild switch --flake path:.#<USER>@<HOST>`.

This is because nixos flakes require git tracking of all used files (there are workarounds but I am yet to find a good one), and `config.nix` should not be tracked as it can vary between machines.

> [!TIP]
> Use `nix flake init -t github:lloyd-g-w/lix#config` to generate a template `config.nix`

If you are using the provided `lloyd` home-manager user, then you should have access to the [nix-helper](https://github.com/nix-community/nh) command `nh`. Further, if you correctly configured the `lix.dir` option, then you should be able to simply run `nh home switch` and `nh os switch` to update the configurations without providing other paths or options.

> [!NOTE]
> This is Evan's personal fork of [lloyd-g-w/lix](https://github.com/lloyd-g-w/lix).
> See [AGENTS.md](AGENTS.md) for how to merge changes from upstream (in short: keep Lloyd's private `lec` input removed).
