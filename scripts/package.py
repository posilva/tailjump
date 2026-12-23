#!/usr/bin/env python3
import hashlib
import io
import re
import sys
import tarfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
if len(sys.argv) != 2 or not re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+(?:[-.][A-Za-z0-9.-]+)?', sys.argv[1]):
    sys.exit('Usage: python3 scripts/package.py v1.2.3')
version = sys.argv[1]
out = root / 'dist' / version
out.mkdir(parents=True, exist_ok=True)
archive = out / 'tailjump.tar.gz'
with tarfile.open(archive, 'w:gz') as tar:
    for name in ['tailjump', 'compose.yaml', 'Dockerfile', 'config.example', 'scripts/entrypoint.sh', 'scripts/install.py']:
        tar.add(root / name, arcname=name)
    data = (version + '\n').encode()
    info = tarfile.TarInfo('VERSION')
    info.size = len(data)
    tar.addfile(info, io.BytesIO(data))
(out / 'tailjump.tar.gz.sha256').write_text(hashlib.sha256(archive.read_bytes()).hexdigest() + '  tailjump.tar.gz\n')
print(out)
