#!/bin/sh
set -eu

green= yellow= red= cyan= reset=
if [ -t 1 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-}" != dumb ]; then
    green=$(printf '\033[32m'); yellow=$(printf '\033[33m')
    red=$(printf '\033[31m'); cyan=$(printf '\033[36m'); reset=$(printf '\033[0m')
fi

DATA=${XDG_DATA_HOME:-$HOME/.local/share}/tailjump
BIN=${TAILJUMP_BIN_DIR:-$HOME/.local/bin}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/tailjump
LINK=$BIN/tailjump
DEFAULT_SOURCE=https://raw.githubusercontent.com/posilva/tailjump
source_url=$DEFAULT_SOURCE
version=main
action=${1:-install}
[ "$#" -eq 0 ] || shift
while [ "$#" -gt 0 ]; do
    case $1 in
        --version) [ "$#" -ge 2 ] || { echo 'Missing version' >&2; exit 1; }; version=$2; shift 2 ;;
        --source) [ "$#" -ge 2 ] || { echo 'Missing source' >&2; exit 1; }; source_url=$2; shift 2 ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done
managed_link() { [ -L "$LINK" ] && [ "$(readlink "$LINK")" = "$DATA/current/tailjump" ]; }
case $action in
    uninstall)
        if managed_link; then rm "$LINK"; elif [ -e "$LINK" ] || [ -L "$LINK" ]; then echo "Leaving unrelated command: $LINK"; fi
        if [ -d "$DATA" ]; then
            [ -f "$DATA/current/RELEASE_SOURCE" ] || { echo "Unrecognized installation: $DATA" >&2; exit 1; }
            rm "$DATA/current"
            for release in "$DATA"/releases/*; do
                [ -d "$release" ] && [ ! -L "$release" ] && [ -f "$release/RELEASE_SOURCE" ] || continue
                rm -rf "$release"
            done
            rmdir "$DATA/releases" 2>/dev/null || true
            rmdir "$DATA" 2>/dev/null || true
        fi
        echo "Application removed. Configuration remains at $CONFIG; containers and volumes remain."
        exit 0 ;;
    install|update) ;;
    *) echo 'Usage: install.sh [install|update|uninstall] [--version main|TAG|SHA] [--source URL]' >&2; exit 2 ;;
esac
case $version in ''|*[!a-zA-Z0-9._-]*|.*|*..*) echo 'Invalid version' >&2; exit 1 ;; esac
command -v curl >/dev/null 2>&1 || { echo 'Install curl first.' >&2; exit 1; }
existing=$(command -v tailjump 2>/dev/null || true)
if [ "$action" = install ] && [ -n "$existing" ] && [ "$existing" != "$LINK" ]; then echo "Command already on PATH: $existing" >&2; exit 1; fi
if [ -e "$LINK" ] || [ -L "$LINK" ]; then
    managed_link || { echo "Command already exists: $LINK" >&2; exit 1; }
    if [ "$action" = install ]; then
        echo 'Existing installation found; checking for updates.'
        action=update
    fi
elif [ "$action" = update ]; then echo 'Managed command link missing; reinstall instead.' >&2; exit 1
fi
if [ "$action" = install ] && { [ -e "$DATA/current" ] || [ -L "$DATA/current" ]; }; then echo "Existing installation: $DATA" >&2; exit 1; fi
if [ "$action" = update ] && [ "$source_url" = "$DEFAULT_SOURCE" ] && [ -f "$DATA/current/RELEASE_SOURCE" ]; then
    saved=$(cat "$DATA/current/RELEASE_SOURCE")
    case $saved in */releases/download) ;; *) source_url=$saved ;; esac
fi
revision=$version
if [ "$source_url" = "$DEFAULT_SOURCE" ]; then
    case $version in
        *[!0-9a-f]*|'') pinned=false ;;
        *) if [ "${#version}" -eq 40 ]; then pinned=true; else pinned=false; fi ;;
    esac
    if ! "$pinned"; then
        revision=
        if [ "$version" = main ] && command -v git >/dev/null 2>&1; then
            revision=$(GIT_TERMINAL_PROMPT=0 git -c credential.helper= ls-remote --exit-code https://github.com/posilva/tailjump.git refs/heads/main 2>/dev/null | awk '$2=="refs/heads/main" {print $1; exit}') || revision=
        fi
        case $revision in *[!0-9a-f]*|'') revision= ;; esac
        if [ "${#revision}" -ne 40 ]; then
            if [ "$version" = main ]; then endpoint=git/ref/heads/main; else endpoint=commits/$version; fi
            metadata=$(curl -fsSL -H 'User-Agent: tailjump-installer' -H 'Cache-Control: no-cache' "https://api.github.com/repos/posilva/tailjump/$endpoint?tailjump=$(date +%s)") || {
                echo "Could not look up $version on GitHub. Check the reference, network access and GitHub API rate limit." >&2
                exit 1
            }
            revision=$(printf '%s\n' "$metadata" | awk -F '\"' '{for (i=1; i<=NF; i++) if ($i=="sha") {print $(i+2); exit}}')
        fi
        case $revision in *[!0-9a-f]*|'') echo 'GitHub returned an invalid commit SHA' >&2; exit 1 ;; esac
        [ "${#revision}" -eq 40 ] || { echo 'GitHub returned an invalid commit SHA' >&2; exit 1; }
    fi
fi
if [ "$action" = update ]; then
    current=$(cat "$DATA/current/VERSION")
    current_revision=$(printf '%s\n' "$current" | sed -n 's/^.*(\([^)]*\))$/\1/p')
    [ -n "$current_revision" ] || current_revision=$current
    current_source=$(cat "$DATA/current/RELEASE_SOURCE")
    case $revision in *[!0-9a-f]*|'') immutable=false ;; *) immutable=true ;; esac
    if "$immutable" && [ "${#revision}" -eq 40 ] && [ "$current_revision" = "$revision" ] && [ "$current_source" = "$source_url" ]; then
        printf '%s%s%s\n' "$green" "Tailjump is already up to date: $current" "$reset"
        exit 0
    fi
    printf '%sInstalled%s: %s\n' "$cyan" "$reset" "$current"
    printf '%sAvailable%s: %s (%s)\n' "$green" "$reset" "$version" "$revision"
    if [ "$source_url" = "$DEFAULT_SOURCE" ] && [ "$current_source" = "$DEFAULT_SOURCE" ]; then
        case $current_revision in *[!0-9a-f]*|'') current_known=false ;; *) current_known=true ;; esac
        if "$current_known" && [ "${#current_revision}" -eq 40 ]; then
            echo "Changes: https://github.com/posilva/tailjump/compare/$current_revision...$revision"
        else
            echo 'Comparison unavailable: the installed commit is not recorded.'
        fi
    else
        echo 'Comparison unavailable for this installation source.'
    fi
fi
if [ "$action" = update ]; then
    echo "Downloading $version ($revision) for review; configuration and volumes are preserved."
else
    echo "Installing $version ($revision) to $DATA; configuration and volumes are preserved."
fi
mkdir -p "$DATA/releases" "$BIN"
stage=$(mktemp -d "$DATA/.stage.XXXXXXXX")
newlink=$DATA/.current-new
target=
linked=false
newlink_owned=false
cleanup() {
    [ ! -d "$stage" ] || rm -rf "$stage"
    if [ -n "$target" ] && [ -d "$target" ]; then rm -rf "$target"; fi
    if "$newlink_owned" && [ -L "$newlink" ]; then rm "$newlink"; fi
    if "$linked" && managed_link; then rm "$LINK"; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
for name in tailjump compose.yaml Dockerfile config.example scripts/entrypoint.sh scripts/install.sh; do
    mkdir -p "$stage/$(dirname "$name")"
    curl -fsSL "$source_url/$revision/$name" -o "$stage/$name"
    [ -s "$stage/$name" ] || { echo "Empty application file: $name" >&2; exit 1; }
done
for name in tailjump scripts/entrypoint.sh scripts/install.sh; do sh -n "$stage/$name"; done
if [ "$action" = update ]; then
    echo 'Configuration and Docker volumes will be kept. Run tailjump up afterward to apply the update.'
    [ -t 0 ] || { echo 'Update requires an interactive terminal for confirmation.' >&2; exit 1; }
    printf '%sInstall this update?%s [y/N] ' "$cyan" "$reset"
    IFS= read -r answer || answer=
    case $answer in y|Y|yes|YES) ;; *) printf '%s%s%s\n' "$yellow" 'Update cancelled.' "$reset"; exit 0 ;; esac
fi
mkdir -p -m 700 "$CONFIG"
if [ ! -e "$CONFIG/settings" ] && [ ! -L "$CONFIG/settings" ]; then
    (umask 077; set -C; cat "$stage/config.example" > "$CONFIG/settings")
    echo "Created $CONFIG/settings; MagicDNS will be configured after login."
fi
printf '%s (%s)\n' "$version" "$revision" > "$stage/VERSION"
printf '%s\n' "$source_url" > "$stage/RELEASE_SOURCE"
chmod 755 "$stage/tailjump" "$stage/scripts/entrypoint.sh" "$stage/scripts/install.sh"
[ ! -e "$newlink" ] && [ ! -L "$newlink" ] || { echo "Unexpected path: $newlink" >&2; exit 1; }
target=$DATA/releases/$version-${stage##*.stage.}
mv "$stage" "$target"
ln -s "$target" "$newlink"
newlink_owned=true
if [ "$action" = install ]; then ln -s "$DATA/current/tailjump" "$LINK"; linked=true; fi
if [ -L "$DATA/current" ]; then
    if mv -fT "$newlink" "$DATA/current" 2>/dev/null; then :
    else mv -fh "$newlink" "$DATA/current"; fi
else
    mv -f "$newlink" "$DATA/current"
fi
newlink_owned=false
target=
linked=false
case :$PATH: in *:"$BIN":*) ;; *) echo "Add $BIN to PATH yourself, or invoke $LINK directly." ;; esac
printf '%sInstalled %s.%s Run tailjump up to apply it.\n' "$green" "$version" "$reset"
