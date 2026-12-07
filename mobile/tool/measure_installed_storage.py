#!/usr/bin/env python3
"""Measure real installed storage through Android's own per-UID statistics.

Temporarily installs same-debug-signed instrumentation, requests no usage access,
reads only Dytava's UID, and removes the helper afterwards. Does not clear data.
"""
import argparse
import json
from pathlib import Path
import subprocess
import zipfile


def run(command):
    return subprocess.check_output([str(part) for part in command], text=True)


def main():
    mobile = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    properties = dict(line.split('=', 1) for line in (mobile/'android/local.properties').read_text().splitlines()
                      if '=' in line and not line.lstrip().startswith('#'))
    sdk = Path(properties['sdk.dir'])
    tools = sdk/'build-tools/36.0.0'
    android = sdk/'platforms/android-35/android.jar'
    adb = [sdk/'platform-tools/adb', '-s', args.device]
    source = mobile/'tool/installed_storage_probe'
    build = mobile/'build/installed_storage_probe'
    classes = build/'classes'
    dex = build/'dex'
    classes.mkdir(parents=True, exist_ok=True)
    dex.mkdir(parents=True, exist_ok=True)
    run(['javac', '-source', '8', '-target', '8', '-bootclasspath', android,
         '-d', classes, source/'StorageProbe.java'])
    run([tools/'d8', '--min-api', '26', '--lib', android, '--output', dex,
         classes/'com/example/dytava/storageprobe/StorageProbe.class'])
    unsigned, aligned, signed = [build/name for name in ['unsigned.apk', 'aligned.apk', 'probe.apk']]
    run([tools/'aapt2', 'link', '-I', android, '--manifest', source/'AndroidManifest.xml',
         '-o', unsigned])
    with zipfile.ZipFile(unsigned, 'a', compression=zipfile.ZIP_DEFLATED) as archive:
        archive.write(dex/'classes.dex', 'classes.dex')
    run([tools/'zipalign', '-f', '4', unsigned, aligned])
    run([tools/'apksigner', 'sign', '--ks', Path.home()/'.android/debug.keystore',
         '--ks-key-alias', 'androiddebugkey', '--ks-pass', 'pass:android',
         '--key-pass', 'pass:android', '--out', signed, aligned])
    run([*adb, 'install', '-t', '-r', signed])
    try:
        output = run([*adb, 'shell', 'am', 'instrument', '-w',
                      'com.example.dytava.storageprobe/.StorageProbe'])
        prefix = 'INSTRUMENTATION_RESULT: storage_json='
        payload = next((line[len(prefix):] for line in output.splitlines() if line.startswith(prefix)), None)
        if payload is None:
            raise RuntimeError(output)
        report = json.loads(payload)
        report['device'] = args.device
        report['method'] = 'StorageStatsManager.queryStatsForUid(own UID), same-signed instrumentation'
        report['note'] = 'Cache is already included in data; total is app+data, not app+data+cache.'
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
        print(json.dumps(report, ensure_ascii=False))
    finally:
        run([*adb, 'uninstall', 'com.example.dytava.storageprobe'])


if __name__ == '__main__':
    main()
