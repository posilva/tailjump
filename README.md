# Tailjump

![Tailjump connects your terminal to devices on your tailnet](assets/tailjump-banner.png)

An SSH jump box for your Tailscale network, running in one Docker container.

## Features

- Connect to tailnet devices by hostname or IP, without a host SSH client.
- Use host SSH ProxyJump for features such as X11 forwarding.
- Automatically configure the MagicDNS suffix after login when available.
- Keep Tailscale identity, SSH host keys and home data across restarts.
- Check the connection, DNS and local SSH port, and run Tailscale commands.
- Review changes before updating; retain configuration and volumes.

**Requires:** Docker with Linux containers, TUN and `NET_ADMIN`/`NET_RAW`; `curl`; a Tailscale account; and MagicDNS for hostnames. Works on compatible macOS and Linux hosts, and Windows through WSL 2 with Docker Desktop. Tailscale is not required on the host.

## Install and connect

```sh
curl -fL https://raw.githubusercontent.com/posilva/tailjump/main/scripts/install.sh -o install-tailjump.sh
less install-tailjump.sh   # inspect before running
sh install-tailjump.sh
```

Add `~/.local/bin` to your PATH if needed. Tailjump detects the MagicDNS suffix after login.

```sh
tailjump doctor
tailjump up
tailjump login                 # authenticate in your browser
tailjump jump user@hostname    # or use a Tailscale IP
```

The destination needs SSH credentials available inside the jump box. For host SSH and X11 forwarding, use `tailjump proxy -X user@hostname` ([setup](docs/usage.md#ssh-proxyjump-and-x11)). `tailjump jump` does not forward your host SSH agent. You can also enter with `tailjump shell`, or configure local SSH with `tailjump ssh-setup`, `tailjump up`, and `tailjump ssh`.

## Everyday commands

```sh
tailjump info                 # connection, DNS and settings
tailjump tailscale status     # run Tailscale commands
tailjump logs                 # add -f to follow
tailjump up --pull            # refresh the stable Tailscale image
tailjump update --list        # recent commits (requires Git)
tailjump update               # review and confirm an app update
tailjump update --version COMMIT  # move to a selected commit
tailjump down                 # stop; preserve data
```

The installer can enable tab completion with your consent; see [shell setup](docs/usage.md#shell-completion). State, SSH host keys and the jump-box home survive container recreation. See the [usage guide](docs/usage.md) for authentication, configuration, uninstall and deleting data, or [troubleshooting](docs/troubleshooting.md) for common problems.
