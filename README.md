# Tailjump

A small SSH jump box on your Tailscale tailnet. It runs Tailscale and SSH together in one container based on the official Tailscale image. Tailscale is not required on the host.

## Prerequisites

Docker with Compose, Python 3, internet access and a Tailscale account. Docker must support Linux containers, `/dev/net/tun` and `NET_ADMIN`/`NET_RAW` (Docker Desktop on macOS or a compatible Linux Docker Engine). MagicDNS must be enabled in the tailnet for hostnames. Docker Desktop runs TUN inside its Linux VM; a macOS host TUN device is not relevant. Corporate policies, rootless Docker and some hosted Docker environments may prevent this setup.

## Get started

Clone your repository, then from the checkout:

```sh
git clone https://github.com/posilva/tailjump.git
cd tailjump
mkdir -p config
cp config.example config/settings
# Edit config/settings: set TAILJUMP_DNS_SUFFIX to your actual tailnet DNS name.
./tailjump doctor
./tailjump up
```

Find the suffix on the Tailscale admin console's DNS page; omit the device name and any leading dot. The default local SSH port is 2222 and the default device name is `tailjump`. Change either in `config/settings`. Restart with `./tailjump up` after changing settings. The config directory is Git-ignored. For installed releases, create `${XDG_CONFIG_HOME:-$HOME/.config}/tailjump/settings` using the settings shown in `config.example` from the repository.

On first start, authenticate interactively on your own device:

```sh
./tailjump login
```

Follow its instructions in your browser. Do not share the login URL. State survives container recreation, so login is normally needed only once. Approve the device in your tailnet if required.

## Enter and connect

```sh
./tailjump shell                     # no host SSH client or key required
ssh user@hostname                    # inside the jump box; short MagicDNS name
ssh user@hostname.example.ts.net     # or the actual full name / Tailscale IP
```

Docker shell access does not forward the host's SSH agent. Destination hosts still need suitable SSH authentication; configure it deliberately inside the persistent home or use the local SSH method below. Tailscale SSH is not assumed. Keep host-key verification enabled and verify fingerprints when first connecting.

To set up local SSH, run these commands on the host:

```sh
./tailjump ssh-setup                 # create or reuse a dedicated host key
./tailjump up                        # apply the authorized public key
./tailjump ssh                       # forwards the agent
ssh-add -l                           # check keys loaded for onward connections
```

Key generation prompts for a passphrase. The private key stays in `~/.ssh/tailjump_ed25519`; its public key is added to `config/authorized_keys` without removing existing entries. The SSH command selects a matching host key when available. You can also manage authorized public keys yourself. On first connection, verify the server fingerprint before accepting it. Generating a key for the jump box does not authorize onward access to other hosts.

Agent forwarding lets processes with access to the forwarded socket request signatures while the session lasts. Use it only on hosts you trust. The SSH server is also reachable by permitted tailnet devices, subject to tailnet policies and public-key authentication; other Docker-network access depends on Docker configuration. The loopback port binding is not a substitute for SSH authentication or network rules.

## Manage

If upgrading from the earlier two-container layout, `./tailjump up` removes the old jump-box container and reuses all three existing volumes. Expect a brief interruption. To update the Tailscale base image, run `TAILJUMP_CONFIG_DIR="$PWD/config" docker compose build --pull` from the checkout, then `./tailjump up`. This pulls the current `stable` image; existing state and settings remain in place. For an installed release, run the same build command from its `current` application directory and set `TAILJUMP_CONFIG_DIR` to the installed configuration directory.

```sh
./tailjump status
./tailjump logs                       # add -f to follow
./tailjump down                       # removes the container, retains volumes
./tailjump up                         # rebuild and restart
./tailjump version
```

Equivalent Compose commands from a checkout require the same settings. For example, export `TAILJUMP_CONFIG_DIR="$PWD/config"` and the values in `config/settings` before `docker compose up -d --build`, `docker compose ps`, `docker compose logs`, `docker compose exec --user tailjump -e HOME=/home/tailjump tailscale sh -l`, or `docker compose down`. Run `./tailjump up` once to generate the resolver configuration. The CLI also works from any directory by absolute path or symlink.

Persistent Docker volumes hold Tailscale identity credentials, SSH server host keys and the jump-box home (including `.ssh/known_hosts` and `.ssh/config`). Protect and back up these volumes appropriately. System packages installed interactively disappear on recreation; extend the Dockerfile reproducibly for extra tools. To deliberately delete **all** persistent state, first run `./tailjump down`, then `docker volume rm tailjump_tailscale-state tailjump_ssh-host-keys tailjump_jumpbox-home`. This loses saved home data and host keys, and requires a new Tailscale device registration; verify and update clients' saved host keys afterwards.

## Optional installation

Once a release exists, download and inspect the installer before running it (replace RELEASE_TAG):

```sh
curl -fL https://raw.githubusercontent.com/posilva/tailjump/RELEASE_TAG/scripts/install.py -o install-tailjump.py
less install-tailjump.py
python3 install-tailjump.py install --version v1.0.0 --source https://github.com/posilva/tailjump/releases/download
```

The default version is `v1.0.0`; choose an existing version explicitly. Installation uses `~/.local/share/tailjump`, `~/.local/bin/tailjump`, and the separate XDG config directory. It detects conflicts and does not edit shell startup files; add the bin directory to PATH yourself if needed. Set `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, or `TAILJUMP_BIN_DIR` to change locations. For a checkout use `./tailjump` directly; update it with Git. The installer checks the release asset against its accompanying SHA-256 file, both obtained from the release URL. A checksum from the same source detects corruption but does **not** independently establish authenticity; verify the checksum against a trusted, independently obtained release announcement before installation where possible. See [release instructions](docs/releases.md).

```sh
tailjump version
tailjump update --version v1.2.3    # staged; settings and volumes retained
tailjump up                         # apply the new image
tailjump uninstall                 # retains settings, containers and volumes
```

Uninstall removes managed application files and the command link only. To remove containers/volumes afterwards, first retain or re-download a checkout and use the removal commands above; remove the config directory separately if desired. Checkout mode refuses update and uninstall. No migration is performed automatically.

## Troubleshooting

- **Docker/TUN:** Run `./tailjump doctor`. Start Docker Desktop or grant your user Docker daemon access; confirm the Docker Linux environment supports TUN and the required capabilities. Doctor cannot prove this without starting a container.
- **Login:** Check `./tailjump logs` and run the interactive `tailscale up` command again. Confirm device approval and tailnet policy.
- **DNS:** Check MagicDNS is enabled and the configured suffix is correct, then recreate with `./tailjump up`. Inside the jump box try `nslookup hostname` and the full name. DNS uses the Tailscale resolver at `100.100.100.100`; public domains depend on tailnet upstream DNS settings. Shared devices from another tailnet may require their full MagicDNS names.
- **SSH:** Check the port and public key, run `./tailjump logs`, and check `ssh-add -l` for onward authentication. If host SSH is unavailable, use `./tailjump shell`.
