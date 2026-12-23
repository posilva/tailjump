# Release preparation

Run `scripts/package.sh v1.2.3` to produce a release archive and SHA-256 checksum under `dist/v1.2.3/`. Publishing is optional; the installer downloads individual files from a GitHub commit. A checksum from the same source does not independently establish authenticity. Review migration requirements before updating; no automatic data migrations are performed.
