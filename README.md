# lix | nixos config

## Rag on server-crivan

Rag runs at **https://100.87.247.237:7070** using the current NetBird
IPv4 address on `wt0`. Anyone who can reach it can read and edit the
workbook. Restrict TCP 7070 to trusted peers in NetBird. Clients need no
passphrase or session link. The server calculates in memory, syncs each
accepted batch to an encrypted log before acknowledging it and snapshots
changes every 30 seconds in a separate process. Startup loads the snapshot
and replays later edits. New workbooks start blank. Existing files take precedence.

Systemd creates private directories for the document and key. Back up
`/var/lib/rag-keys/workbook.key` securely and separately from the data.
The local files require this key. For a consistent offline backup, stop
writes and copy `/var/lib/rag/workbook.rag` and `workbook.rag.log` together.
The log grows over time. See [Rag recovery](https://github.com/evan-a-w/rag/blob/main/docs/state.md).
The server can decrypt the files. Limit access to the machine and its backups.

```sh
sudo nixos-rebuild switch --flake path:.#server-crivan
systemctl is-active cron rag rag-https
```

A separate archive reader batches changes into encrypted objects under
`/var/lib/rag/archive`. Back up **`/var/lib/rag-keys/archive.recovery`**
off-host after the first start. It can recover the remote archive independently
of the live workbook key. See [archive recovery](https://github.com/evan-a-w/rag/blob/main/docs/archive.md).

To enable Git publication, put the absolute path of a dedicated private
checkout on one line in `~/.config/rag/backup-repo`. Its branch must be
`main` and remote `origin`. Keep Git authentication in the user's SSH setup.
The publisher gets a read-only mount of the encrypted objects and runs as
`evan` once a minute. Remove the path file to pause publication.
Check `systemctl status rag-publish.timer` and
`journalctl -u rag-publish.service -u rag.service` for errors.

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
