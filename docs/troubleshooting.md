# Troubleshooting

Run `tailjump doctor`, `tailjump info`, and `tailjump logs --tail 50` first. DNS checks use the configured device name, which can differ if the device was renamed in Tailscale. Remove authentication URLs and other sensitive information before sharing logs. From a checkout, use `./tailjump` in these commands.

## Container won't start

Check that Docker is running and your user can access its daemon. On macOS, TUN support is needed inside Docker Desktop's Linux VM; on Windows, use a WSL 2 Linux shell with Docker Desktop integration. The Docker environment must permit `/dev/net/tun`, `NET_ADMIN`, and `NET_RAW`. `tailjump doctor` can't prove those capabilities without running the container. Check logs for the actual error and follow the host's Docker instructions; don't change host security controls to bypass a restriction.

## Tailscale login

Run `tailjump login` and follow its browser instructions. Don't share the login URL. Check whether the device requires approval in the Tailscale admin console and inspect `tailjump logs --tail 50` if it remains disconnected. `tailjump down` preserves Tailscale state; deleting the Tailscale volume requires a new registration.

## SSH: permission denied (publickey)

First configure the key and restart so the server reads it:

```sh
tailjump ssh-setup
tailjump up
tailjump ssh
```

Setup checks whether the running server has the current authorized keys. It creates or reuses `~/.ssh/tailjump_ed25519` and adds its public key to `${XDG_CONFIG_HOME:-$HOME/.config}/tailjump/authorized_keys`. It never needs you to copy a private key into Tailjump. Check `tailjump logs --tail 50` for the server's reason if login still fails. Compare `ssh-keygen -lf ~/.ssh/tailjump_ed25519.pub` with `ssh-keygen -lf "${XDG_CONFIG_HOME:-$HOME/.config}/tailjump/authorized_keys"`; the fingerprints should match an authorized key. If the private key is passphrase-protected, enter its passphrase when prompted. `tailjump shell` is available without host SSH authentication.

## SSH: remote host identification changed

This can happen after deleting the SSH host-key volume, or if a different service uses the configured port. Run `tailjump ssh-setup`: it removes stale local entries only if it can verify that the port presents the running container's key. If it can't verify the port, it leaves the entry alone.

Before accepting a new fingerprint, inspect the key inside the container and compare it with the SSH prompt:

```sh
tailjump shell
ssh-keygen -lf /etc/ssh/host-keys/ssh_host_ed25519_key.pub
exit
```

If fingerprints differ, stop and investigate what is listening on the port. Never disable host-key verification. For a deliberately replaced key, after independently confirming the fingerprint, you can remove the old entry with `ssh-keygen -R '[127.0.0.1]:2222'` (substitute your configured port), then reconnect and confirm the fingerprint.

## Onward SSH or DNS fails

Run `tailjump shell` and try `nslookup DEVICE` and `nslookup DEVICE.YOUR-TAILNET.ts.net`. Check that MagicDNS is enabled, `TAILJUMP_DNS_SUFFIX` is correct in `${XDG_CONFIG_HOME:-$HOME/.config}/tailjump/settings`, and run `tailjump up` after editing. Tailnet names use the Tailscale resolver; public DNS uses Docker’s configured resolver. Devices shared from another tailnet may need their full names.

Destination hosts must authorize the key used for onward SSH. `tailjump ssh` forwards the host SSH agent; check it with `ssh-add -l` on the host. `tailjump jump` and `tailjump shell` do not forward that agent. A process with access to a forwarded agent can request signatures, so forward it only to trusted hosts.

## Installation or update

If `tailjump` isn't found, invoke `~/.local/bin/tailjump` directly or add `~/.local/bin` to your shell's `PATH`. For zsh, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` and open a new terminal.

`tailjump update` shows the revisions and a comparison link when available, then asks before applying an update. A cancelled or failed update keeps the existing installation. If the installed updater is old or doesn't find the current version, download and inspect the installer again using the [README](../README.md#install-and-start), then rerun it; it checks the existing installation and offers an update. No GitHub CLI is needed.
