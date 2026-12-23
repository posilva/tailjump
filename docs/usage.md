# Usage

## Installation and configuration

The installer downloads application files from GitHub at a resolved commit. `main` is the default; use `sh install-tailjump.sh install --version v1.2.3` for an existing tag or specify a full commit SHA. Trust depends on GitHub and the selected commit. Rerunning the installer checks for updates and asks before applying changes. `tailjump update --list` shows the latest ten commits (requires Git); use `tailjump update --version COMMIT` to move to a listed commit. Update previews include commit messages when Git is available. Older versions may not support your current configuration or persistent data; reverting the app does not reverse data changes or pin the Tailscale image.

The application is stored under `${XDG_DATA_HOME:-$HOME/.local/share}/tailjump` and the command link under `${TAILJUMP_BIN_DIR:-$HOME/.local/bin}`. Configuration is separate, under `${XDG_CONFIG_HOME:-$HOME/.config}/tailjump`. The installer does not change PATH; add the bin directory yourself if needed. It offers to enable completion with your consent.

After login, Tailjump detects the MagicDNS suffix and saves it if the setting is empty. If detection is unavailable, set `TAILJUMP_DNS_SUFFIX` in `settings` to the name from the Tailscale admin console DNS page, without a leading dot or device name. The device name and local SSH port can also be changed there. Run `tailjump up` after editing. The `config.example` file documents the available settings.

From a checkout, run `./tailjump` instead. Existing checkout `config/` settings are copied to the XDG location on the next `up` or `ssh-setup` if that location doesn't already exist.

## Shell completion

Tailjump can complete commands, common options and device names visible in `tailjump tailscale status`. Enable it for the current shell:

```sh
# zsh
eval "$(tailjump completion zsh)"
# Bash: use this instead
eval "$(tailjump completion bash)"
```

For future shells, add the appropriate line to `~/.zshrc` or `~/.bashrc` after adding Tailjump to PATH. A Bash login shell must also be configured to read `~/.bashrc`. The installer offers to add a guarded completion line to your shell startup file only if you agree. Uninstall leaves this harmless line in place; remove it manually if desired. Device completion requires the container to be running and connected.

## SSH access

`tailjump jump user@hostname` runs the SSH client inside the jump box and accepts normal SSH options. Use a short name, a full MagicDNS name or a Tailscale IP. Devices shared from another tailnet may require their full names. Tailnet DNS uses Tailscale's resolver; other names use Docker's configured DNS.

Destination hosts must accept credentials available inside the jump box. `tailjump jump` and `tailjump shell` do **not** forward the host SSH agent. You can generate an onward key inside `tailjump shell` and authorize its public key on the destination. Do not copy private keys into the project or image.

To SSH into the jump box from your host, run `tailjump ssh-setup`, `tailjump up`, and `tailjump ssh`. Setup creates or reuses a host key and authorizes its public half. It removes stale local host keys only after verifying the running container against the SSH port. Verify fingerprints before accepting new host keys; never disable host-key verification.

`tailjump ssh` forwards your SSH agent. A process with access to a forwarded agent can request signatures during the session; forward it only to trusted hosts. Check loaded keys with `ssh-add -l`.

The SSH server may also be reachable from permitted tailnet devices and, depending on Docker configuration, other Docker networks. Binding the published host port to loopback is not a substitute for authentication or network policy.

## SSH ProxyJump and X11

`tailjump proxy user@hostname` uses the host SSH client with Tailjump as a ProxyJump. Host SSH configuration and host keys apply to the destination, and the host must have credentials accepted by both the jump box and destination. If you use the dedicated Tailjump key, load it into your host agent first:

```sh
ssh-add ~/.ssh/tailjump_ed25519
tailjump proxy -X user@hostname
```

`-X` requests X11 forwarding. On macOS, install and run XQuartz; Linux needs an X server or Xwayland, and Windows users need an X server accessible from WSL. The destination SSH server must allow X11 forwarding and have `xauth`. Once connected, launch an X11 application on the destination. The jump box needs SSH TCP forwarding enabled; its default configuration permits it. `tailjump jump` and Docker shell sessions do not forward the host display.

X11 forwarding gives the remote application access to your local display. Use it only with trusted destinations and verify SSH host fingerprints. Do not use trusted forwarding (`-Y`) unless you understand and accept the additional access it grants.

## Lifecycle and data

`tailjump up` retains an unchanged running container; `tailjump up --pull` checks for a newer stable Tailscale image. `tailjump down` removes the container but retains the Tailscale identity, SSH server host keys and jump-box home. Volumes can contain sensitive data; protect their access and backups. Packages installed interactively disappear on recreation, so extend the Dockerfile for extra tools.

`tailjump uninstall` removes managed application files and the command link, retaining configuration, containers and volumes. To deliberately erase **all** persistent Docker data:

```sh
tailjump down
docker volume rm tailjump_tailscale-state tailjump_ssh-host-keys tailjump_jumpbox-home
```

This deletes the home directory and host keys and requires a new tailnet registration and host-key verification. Remove the configuration directory separately if desired.

## Docker Compose

From a checkout, export `TAILJUMP_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tailjump"` and the values in `settings` before using Compose directly. Examples: `docker compose ps`, `docker compose logs`, and `docker compose exec --user tailjump -e HOME=/home/tailjump tailscale sh -l`. Run `./tailjump up` once to create the resolver configuration.

Set `NO_COLOR` to disable colored output. See [troubleshooting](troubleshooting.md) for connection and update problems.
