# Tailjump

Tailjump is a single-container SSH jump box on your Tailscale network. It retains its Tailscale identity, SSH host keys and home directory across restarts.

## Requirements

macOS with Docker Desktop, or Linux with Docker Engine and Compose. Windows users can run it from a WSL 2 Linux shell with Docker Desktop WSL integration. Docker must support Linux containers, `/dev/net/tun`, `NET_ADMIN` and `NET_RAW`. You also need `curl`, a Tailscale account and MagicDNS enabled for hostnames. Tailscale is not required on the host.

## Install and start

Download and inspect the installer before running it:

```sh
curl -fL https://raw.githubusercontent.com/posilva/tailjump/main/scripts/install.sh -o install-tailjump.sh
less install-tailjump.sh
sh install-tailjump.sh
```

Rerunning the installer checks for updates and asks before applying changes. The installer uses `main` by default. Use `sh install-tailjump.sh install --version v1.2.3` for an existing tag, or a full commit SHA. It downloads files from GitHub pinned to the resolved commit; trust depends on GitHub and the selected commit. It installs under `~/.local/share/tailjump` and links `~/.local/bin/tailjump` without modifying PATH. Add that directory to PATH if needed.

Edit `${XDG_CONFIG_HOME:-$HOME/.config}/tailjump/settings`, which is created on install or first start. Set `TAILJUMP_DNS_SUFFIX` to the tailnet name shown on the Tailscale admin DNS page; do not include a device name or leading dot. Device name and local SSH port are also configurable there. Then:

```sh
tailjump doctor
tailjump up
tailjump login       # authenticate in your browser; don't share the login URL
tailjump shell       # enter without a host SSH client or key
```

For a checkout, run `./tailjump` instead. Existing `config/` settings are copied to the XDG location on the next `up` or `ssh-setup` if that location doesn't already exist.

## Connect

Connect through the jump box with a short hostname, full MagicDNS name or Tailscale IP:

```sh
tailjump jump user@hostname
tailjump jump user@100.x.y.z
```

This uses the SSH client and persistent SSH configuration inside the jump box; it also accepts SSH options. You can instead run `tailjump shell` and connect with `ssh user@hostname`. Destination hosts need their own SSH authentication; `tailjump jump` and Docker shell access do not forward your host agent. Shared devices from another tailnet may need full names. Tailnet names use the Tailscale resolver; other names use Docker’s configured DNS.

For host SSH access:

```sh
tailjump ssh-setup   # set up your key and check saved host keys
tailjump up          # apply the public key
tailjump ssh         # verify the server fingerprint on first connection
```

Setup removes stale local host keys only after verifying the running container against the SSH port; confirm the new fingerprint when connecting. The private key stays on the host. `tailjump ssh` forwards your SSH agent: a process with access to the forwarded socket can request signatures during the session. Check loaded keys with `ssh-add -l`. Never disable host-key verification. The server may also be reachable from permitted tailnet devices or Docker networks; loopback port binding is not a substitute for authentication or network policy.

## Manage and troubleshoot

```sh
tailjump info         # settings, Tailscale version, IP and container status
tailjump tailscale status  # run Tailscale CLI commands in the container
tailjump status
tailjump logs         # add -f to follow
tailjump down         # removes container, keeps volumes
tailjump up           # start or apply changes
tailjump up --pull    # refresh the stable Tailscale image
tailjump update       # review changes and confirm before updating
tailjump uninstall    # remove application and command; configuration and volumes remain
```

`tailjump up` retains an unchanged running container; `tailjump up --pull` checks for a newer stable Tailscale image. Both retain all volumes. Equivalent Compose commands include `docker compose ps`, `docker compose logs`, and `docker compose exec --user tailjump -e HOME=/home/tailjump tailscale sh -l`; export `TAILJUMP_CONFIG_DIR` and the settings first.

Output uses color in supported terminals; set `NO_COLOR` to disable it. See the [troubleshooting guide](docs/troubleshooting.md) for Docker, login, SSH, DNS and update problems.

Volumes contain sensitive identity and home data; protect backups. System packages installed interactively disappear on recreation, so extend the Dockerfile for extra tools. To deliberately erase **all** persistent data, run `tailjump down` then `docker volume rm tailjump_tailscale-state tailjump_ssh-host-keys tailjump_jumpbox-home`. This requires a new tailnet registration and SSH host-key verification. Remove the configuration directory separately if desired.
