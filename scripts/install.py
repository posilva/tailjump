#!/usr/bin/env python3
"""Install a published Tailjump release without administrator privileges."""
import argparse
import hashlib
import io
import os
import re
import shutil
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

DATA = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share')) / 'tailjump'
BIN = Path(os.environ.get('TAILJUMP_BIN_DIR', Path.home() / '.local/bin'))
LINK = BIN / 'tailjump'
CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'tailjump'
DEFAULT_VERSION = 'v1.0.0'
FILES = {'tailjump', 'compose.yaml', 'Dockerfile', 'config.example', 'scripts/entrypoint.sh', 'scripts/install.py', 'VERSION'}

def download(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        return response.read()

def managed_link():
    return LINK.is_symlink() and os.readlink(LINK) == str(DATA / 'current' / 'tailjump')

def install(version, source, updating=False):
    if not re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+(?:[-.][A-Za-z0-9.-]+)?', version): raise ValueError('Select a version like v1.2.3')
    if not source or 'OWNER/REPO' in source: raise ValueError('Set --source to https://github.com/OWNER/REPO/releases/download (or a trusted release fixture URL)')
    existing = shutil.which('tailjump')
    if not updating and existing and Path(existing).absolute() != LINK.absolute():
        raise ValueError(f'Command already on PATH: {existing}')
    if LINK.exists() or LINK.is_symlink():
        if not managed_link(): raise ValueError(f'{LINK} already exists and is not managed by Tailjump')
        if not updating: raise ValueError('Tailjump is already installed; use tailjump update')
    elif updating: raise ValueError('Managed command link is missing; reinstall instead')
    if not updating and (DATA / 'current').exists(): raise ValueError(f'Existing installation at {DATA}; do not overwrite it')
    url = source.rstrip('/') + '/' + version
    print(f'Installing {version} to {DATA}; configuration and Docker volumes are preserved.', flush=True)
    archive = download(url + '/tailjump.tar.gz')
    checksum = download(url + '/tailjump.tar.gz.sha256').decode().split()[0]
    if not re.fullmatch(r'[a-fA-F0-9]{64}', checksum) or hashlib.sha256(archive).hexdigest() != checksum.lower(): raise ValueError('Release checksum mismatch')
    DATA.mkdir(parents=True, exist_ok=True)
    BIN.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.stage-', dir=DATA) as temp:
        stage = Path(temp)
        with tarfile.open(fileobj=io.BytesIO(archive), mode='r:gz') as tar:
            members = tar.getmembers()
            names = [m.name for m in members if m.isfile()]
            if set(names) != FILES or len(names) != len(FILES) or any(not (m.isfile() or m.isdir()) or m.name.startswith('/') or '..' in Path(m.name).parts for m in members): raise ValueError('Unexpected or unsafe release contents')
            for member in members:
                if member.isfile():
                    dest = stage / member.name
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    with tar.extractfile(member) as src, dest.open('wb') as out: shutil.copyfileobj(src, out)
        if (stage / 'VERSION').read_text().strip() != version: raise ValueError('Release version does not match selected version')
        for name in ('tailjump', 'scripts/entrypoint.sh', 'scripts/install.py'): (stage / name).chmod(0o755)
        (stage / 'RELEASE_SOURCE').write_text(source + '\n')
        releases = DATA / 'releases'
        releases.mkdir(exist_ok=True)
        target = releases / version
        if target.exists(): raise ValueError(f'Release already exists: {target}; choose another version')
        os.rename(stage, target)
        newlink = DATA / '.current-new'
        try:
            if newlink.exists() or newlink.is_symlink(): raise ValueError(f'Unexpected path: {newlink}')
            newlink.symlink_to(target)
            if not updating:
                LINK.symlink_to(DATA / 'current' / 'tailjump')
            os.replace(newlink, DATA / 'current')
        except Exception:
            if newlink.is_symlink(): newlink.unlink()
            if not updating and managed_link(): LINK.unlink()
            shutil.rmtree(target)
            raise
    if str(BIN) not in os.environ.get('PATH', '').split(os.pathsep): print(f'Add {BIN} to PATH yourself, or invoke {LINK} directly.')
    print(f'Installed {version}. Run tailjump up to rebuild/restart containers; review release notes for migrations.')

def uninstall():
    if LINK.is_symlink() and managed_link(): LINK.unlink()
    elif LINK.exists() or LINK.is_symlink(): print(f'Leaving unrelated command {LINK}')
    if DATA.exists():
        if not (DATA / 'current' / 'RELEASE_SOURCE').is_file(): raise ValueError(f'Cannot identify installation at {DATA}; left untouched')
        (DATA / 'current').unlink()
        releases = DATA / 'releases'
        if releases.is_dir():
            for release in releases.iterdir():
                if release.is_dir() and not release.is_symlink() and (release / 'RELEASE_SOURCE').is_file():
                    shutil.rmtree(release)
            if not any(releases.iterdir()): releases.rmdir()
        if not any(DATA.iterdir()): DATA.rmdir()
    print(f'Application removed. Configuration remains at {CONFIG}; containers and volumes remain. See README for removal.')

def main():
    parser = argparse.ArgumentParser(description='Install or manage a user-level Tailjump release')
    parser.add_argument('action', nargs='?', choices=['install', 'update', 'uninstall'], default='install')
    parser.add_argument('--version', default=DEFAULT_VERSION)
    parser.add_argument('--source', help='Release download base URL, ending in /releases/download')
    args = parser.parse_args()
    if args.action == 'uninstall': uninstall(); return
    source = args.source
    if not source and args.action == 'update' and (DATA / 'current' / 'RELEASE_SOURCE').is_file(): source = (DATA / 'current' / 'RELEASE_SOURCE').read_text().strip()
    install(args.version, source, args.action == 'update')

if __name__ == '__main__':
    try: main()
    except (OSError, ValueError, tarfile.TarError) as e:
        print('installer: ' + str(e), file=sys.stderr); sys.exit(1)
