# Notes for agents

This repo (`evan-a-w/lix`) is Evan's personal fork of Lloyd's config,
`github.com/lloyd-g-w/lix`. Only Evan uses it. Evan's machines are
`server-crivan` and `wsl` (branch `wsl`); the other hosts are Lloyd's, kept
only to make merging from upstream easier.

## Merging from upstream

    git remote add upstream git@github.com:lloyd-g-w/lix.git  # if missing
    git fetch upstream
    git merge upstream/main

Take upstream's changes, then make them work for Evan's use: edit shared
modules directly for Evan (user `evan`, `/home/evan`, his machines) rather than
adding options or per-host overrides to keep Lloyd's setup working. Lloyd's
hosts don't need to keep working. Keep these edits small so later merges
conflict little. In particular:

- **`nixos/modules/prigh-worker.nix`** runs as `evan` in `/home/evan`.
  Upstream hard-codes `lloyd`; on a conflict, take upstream's version and
  change `lloyd` to `evan` again.

Also fix the merge so that what this fork has removed stays removed:

- **`lec`** is Lloyd's private secrets repo (`git+ssh://git@github.com/lloyd-g-w/lec`),
  and Evan cannot fetch it. If the merge brings it back, delete the `lec`
  input from `flake.nix`, delete `nixos/modules/secrets.nix`, and remove every
  import of it (desktop, laptop, `nixos/hosts/servers/common.nix`). Do the
  same for any other new input that points at a private repo of Lloyd's.
- **`flake.lock`:** don't hand-merge conflicts. Keep the local (Evan's) side,
  then run `nix flake lock` to re-lock it against `flake.nix`.
- **Check** that the hosts still evaluate, e.g.
  `nix eval --raw .#nixosConfigurations.server-crivan.config.system.build.toplevel.drvPath`.
