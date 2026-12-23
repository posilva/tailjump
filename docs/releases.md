# Release preparation

Run `python3 scripts/package.py v1.2.3` to produce `dist/v1.2.3/tailjump.tar.gz` and `tailjump.tar.gz.sha256`. The archive includes all files required for the CLI and Compose build. Publish both assets on the matching GitHub release only after a repository exists and publishing is authorized. Publish or communicate the checksum through a separately trusted channel; the accompanying checksum alone cannot authenticate the archive. Review release notes and any migration requirements before updating. No automatic data migrations are performed.
