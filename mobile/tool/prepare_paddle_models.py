#!/usr/bin/env python3
"""Stage checksum-locked official model assets for the opt-in Android benchmark.

No runtime downloads. Normal app builds never include this asset directory.
"""
import argparse
import hashlib
import json
import subprocess
import tarfile
import tempfile
from pathlib import Path


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant', default='tiny')
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    lock = json.loads((root/'research/ocr/models.lock.json').read_text())
    if args.variant not in lock['variants']:
        parser.error('Variant has no verified artifact lock')
    pack = lock['variants'][args.variant]
    destination = root/'mobile/android/paddle-models/assets'
    if args.verify_only:
        for file in pack['files'].values():
            data = (destination/file['path']).read_bytes()
            if digest(data) != file['sha256']:
                raise ValueError('Model checksum mismatch')
    else:
        with tempfile.TemporaryDirectory(prefix='dytava-models-') as temporary:
            staged = {}
            for component, archive in pack['archives'].items():
                path = Path(temporary)/f'{component}.tar'
                subprocess.run(['curl', '-sSL', '--fail', '--max-time', '120',
                                '-o', str(path), archive['url']], check=True)
                if digest(path.read_bytes()) != archive['sha256']:
                    raise ValueError('Upstream archive changed; review and update lock explicitly')
                with tarfile.open(path) as tar:
                    for role, file in pack['files'].items():
                        if file['archive'] != component:
                            continue
                        member = tar.getmember(file['member'])
                        if not member.isfile() or member.size > 50*1024*1024:
                            raise ValueError('Invalid archive member')
                        data = tar.extractfile(member).read()
                        if len(data) != file['bytes'] or digest(data) != file['sha256']:
                            raise ValueError('Model checksum mismatch')
                        staged[role] = data
            for role, data in staged.items():
                path = destination/pack['files'][role]['path']
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
    manifest = destination/'models/paddle/manifest.json'
    if args.verify_only:
        if json.loads(manifest.read_text()) != pack:
            raise ValueError('Model pack manifest does not match the lock')
    else:
        manifest.write_text(json.dumps(pack, indent=2)+'\n')
    print(json.dumps({'engine': pack['engineId'], 'bytes': sum(f['bytes'] for f in pack['files'].values()),
                      'verified': True}))


if __name__ == '__main__':
    main()
