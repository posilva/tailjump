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
list=false
action=${1:-install}
requested_action=$action
[ "$#" -eq 0 ] || shift
while [ "$#" -gt 0 ]; do
    case $1 in
        --version) [ "$#" -ge 2 ] || { echo 'Missing version' >&2; exit 1; }; version=$2; shift 2 ;;
        --list) list=true; shift ;;
        --source) [ "$#" -ge 2 ] || { echo 'Missing source' >&2; exit 1; }; source_url=$2; shift 2 ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done
managed_link() { [ -L "$LINK" ] && [ "$(readlink "$LINK")" = "$DATA/current/tailjump" ]; }
offer_completion() {
    [ "$requested_action" = install ] && [ -t 0 ] && [ -t 1 ] || return 0
    shell_name=${SHELL:-}
    shell_name=${shell_name##*/}
    case $shell_name in
        zsh) startup_file=${ZDOTDIR:-$HOME}/.zshrc ;;
        bash) startup_file=$HOME/.bashrc ;;
        *) echo 'Shell not detected; see the usage guide to enable completion.'; return 0 ;;
    esac
    if [ -f "$startup_file" ] && grep -Eq "^[[:space:]]*[^#[:space:]].*tailjump[[:space:]]+completion[[:space:]]+$shell_name" "$startup_file"; then
        echo "Tailjump completion is already configured in $startup_file."
        return 0
    fi
    if ! "$LINK" completion "$shell_name" >/dev/null 2>&1; then
        echo 'Installed version does not support shell completion.'
        return 0
    fi
    completion_line="command -v tailjump >/dev/null 2>&1 && eval \"\$(tailjump completion $shell_name)\""
    echo "To enable $shell_name completion, add this line to $startup_file:"
    printf '  %s\n' "$completion_line"
    printf 'Add this line? [y/N] '
    IFS= read -r answer || answer=
    case $answer in y|Y|yes|YES) ;; *) echo 'Shell configuration unchanged.'; return 0 ;; esac
    if {
        if [ -s "$startup_file" ] && [ "$(tail -c 1 "$startup_file" | wc -l | tr -d ' ')" = 0 ]; then printf '\n'; fi
        printf '%s\n' "$completion_line"
    } >> "$startup_file"; then
        echo "Added completion to $startup_file. Start a shell that reads it, or run: eval \"\$(tailjump completion $shell_name)\""
    else
        echo "Could not write $startup_file; add the line shown above manually." >&2
    fi
}
if "$list" && [ "$action" != update ]; then echo 'Use --list with update.' >&2; exit 1; fi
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
case $version in ''|-*|*[!a-zA-Z0-9._-]*|.*|*..*) echo 'Invalid version' >&2; exit 1 ;; esac
is_sha() {
    case $1 in *[!0-9a-f]*|'') return 1 ;; esac
    [ "${#1}" -eq 40 ]
}
installed_revision() {
    [ -f "$DATA/current/VERSION" ] || return 0
    saved_version=$(cat "$DATA/current/VERSION")
    saved_revision=$(printf '%s\n' "$saved_version" | sed -n 's/^.*(\([^)]*\))$/\1/p')
    printf '%s\n' "${saved_revision:-$saved_version}"
}
if "$list"; then
    [ "$action" = update ] && [ "$version" = main ] && [ "$source_url" = "$DEFAULT_SOURCE" ] || {
        echo 'Use --list with update and the default GitHub source.' >&2; exit 1;
    }
    command -v git >/dev/null 2>&1 || { echo 'Install Git to list commit messages.' >&2; exit 1; }
    history_dir=$(mktemp -d "${TMPDIR:-/tmp}/tailjump-history.XXXXXXXX")
    trap 'rm -rf "$history_dir"' EXIT
    trap 'exit 1' HUP INT TERM
    git init --bare --quiet "$history_dir/repo"
    if ! GIT_TERMINAL_PROMPT=0 git -C "$history_dir/repo" -c credential.helper= fetch --quiet --depth=10 --filter=blob:none --no-tags https://github.com/posilva/tailjump.git refs/heads/main; then
        echo 'Could not fetch commit history from GitHub.' >&2
        exit 1
    fi
    current_revision=$(installed_revision)
    printf '%sRecent commits on main%s (newest first):\n' "$cyan" "$reset"
    git -C "$history_dir/repo" log -10 --date=short --format='%H %h %ad %s' FETCH_HEAD |
        LC_ALL=C tr -d '\000-\010\013\014\016-\037\177' |
        while IFS=' ' read -r full short date message; do
            if [ "$full" = "$current_revision" ]; then marker=' (installed)'; else marker=; fi
            printf '%s  %s  %s%s\n' "$short" "$date" "$message" "$marker"
        done
    exit 0
fi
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
    current_revision=$(installed_revision)
    current_source=$(cat "$DATA/current/RELEASE_SOURCE")
    current_message=unavailable
    target_message=unavailable
    if [ "$source_url" = "$DEFAULT_SOURCE" ] && command -v git >/dev/null 2>&1 && is_sha "$revision"; then
        history_dir=$(mktemp -d "${TMPDIR:-/tmp}/tailjump-history.XXXXXXXX")
        trap 'rm -rf "$history_dir"' EXIT
        trap 'exit 1' HUP INT TERM
        if git init --bare --quiet "$history_dir/repo"; then
            if is_sha "$current_revision"; then
                GIT_TERMINAL_PROMPT=0 git -C "$history_dir/repo" -c credential.helper= fetch --quiet --depth=1 --filter=blob:none --no-tags https://github.com/posilva/tailjump.git "$current_revision" 2>/dev/null || true
                current_message=$(git -C "$history_dir/repo" show -s --format=%s "$current_revision" 2>/dev/null | LC_ALL=C tr -d '\000-\010\013\014\016-\037\177') || current_message=
                [ -n "$current_message" ] || current_message=unavailable
            fi
            if [ "$current_revision" = "$revision" ]; then
                target_message=$current_message
            else
                GIT_TERMINAL_PROMPT=0 git -C "$history_dir/repo" -c credential.helper= fetch --quiet --depth=1 --filter=blob:none --no-tags https://github.com/posilva/tailjump.git "$revision" 2>/dev/null || true
                target_message=$(git -C "$history_dir/repo" show -s --format=%s "$revision" 2>/dev/null | LC_ALL=C tr -d '\000-\010\013\014\016-\037\177') || target_message=
                [ -n "$target_message" ] || target_message=unavailable
            fi
        fi
        rm -rf "$history_dir"
        trap - EXIT HUP INT TERM
    fi
    if is_sha "$revision" && [ "$current_revision" = "$revision" ] && [ "$current_source" = "$source_url" ]; then
        printf '%s%s%s\n' "$green" "Tailjump is already up to date: $current" "$reset"
        echo "Commit: $current_message"
        offer_completion
        exit 0
    fi
    printf '%sInstalled%s: %s\n' "$cyan" "$reset" "$current"
    echo "  $current_message"
    printf '%sAvailable%s: %s (%s)\n' "$green" "$reset" "$version" "$revision"
    echo "  $target_message"
    if [ "$source_url" = "$DEFAULT_SOURCE" ] && [ "$current_source" = "$DEFAULT_SOURCE" ]; then
        case $current_revision in *[!0-9a-f]*|'') current_known=false ;; *) current_known=true ;; esac
        if "$current_known" && [ "${#current_revision}" -eq 40 ]; then
            echo "Changes: https://github.com/posilva/tailjump/compare/$current_revision...$revision"
            echo "Reverse comparison: https://github.com/posilva/tailjump/compare/$revision...$current_revision"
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
offer_completion
