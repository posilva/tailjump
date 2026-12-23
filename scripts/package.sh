#!/bin/sh
set -eu
version=${1:-}
case $version in v[0-9]*.[0-9]*.[0-9]*) ;; *) echo 'Usage: scripts/package.sh v1.2.3' >&2; exit 1 ;; esac
case $version in *[!a-zA-Z0-9._-]*|*..*) echo 'Invalid version' >&2; exit 1 ;; esac
root=$(CDPATH= cd -P -- "$(dirname "$0")/.." && pwd)
out=$root/dist/$version
mkdir -p "$out"
stage=$(mktemp -d "${TMPDIR:-/tmp}/tailjump-package.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/scripts"
cp "$root/tailjump" "$root/compose.yaml" "$root/Dockerfile" "$root/config.example" "$stage/"
cp "$root/scripts/entrypoint.sh" "$root/scripts/install.sh" "$stage/scripts/"
printf '%s\n' "$version" > "$stage/VERSION"
tar -czf "$out/tailjump.tar.gz" -C "$stage" tailjump compose.yaml Dockerfile config.example scripts/entrypoint.sh scripts/install.sh VERSION
if command -v sha256sum >/dev/null 2>&1; then (cd "$out" && sha256sum tailjump.tar.gz > tailjump.tar.gz.sha256)
else (cd "$out" && shasum -a 256 tailjump.tar.gz > tailjump.tar.gz.sha256); fi
printf '%s\n' "$out"
