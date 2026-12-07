#!/usr/bin/env python3
"""Build/check an ARM64 ML Kit APK optimized for low installed storage (or legacy compact download)."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def inspect(path):
    with zipfile.ZipFile(path) as archive:
        infolist = archive.infolist()
        natives = [item for item in infolist
                   if item.filename.startswith('lib/') and item.filename.endswith('.so')]
        assets = [item for item in infolist if item.filename.startswith('assets/')]
        return {
            'bytes': path.stat().st_size,
            'uncompressed_bytes': sum(item.file_size for item in infolist),
            'native_bytes': sum(item.file_size for item in natives),
            'sha256': sha256(path.read_bytes()),
            'abis': sorted({item.filename.split('/')[1] for item in natives}),
            'native_libraries': [
                {'path': item.filename, 'bytes': item.file_size,
                 'compressed_bytes': item.compress_size, 'zip_method': item.compress_type,
                 'sha256': sha256(archive.read(item))} for item in natives],
            'assets': {item.filename: sha256(archive.read(item)) for item in assets},
            'experimental_components_present': any(
                'onnxruntime' in item.filename.lower() or 'opencv' in item.filename.lower()
                or item.filename.startswith('assets/models/paddle/')
                for item in infolist),
        }


def main():
    mobile = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--max-mb', type=float, default=38,
                        help='Maximum signed APK size in decimal MB (default: 38)')
    parser.add_argument('--legacy-compact-apk', action='store_true',
                        help='Compress native libraries inside APK (smaller download, larger installed storage)')
    parser.add_argument('--report', type=Path,
                        default=mobile/'build/app/outputs/compact-apk-report.json')
    args = parser.parse_args()
    if args.max_mb <= 0:
        parser.error('--max-mb must be positive')
    apk = mobile/'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk'
    previous = inspect(apk) if apk.exists() else None
    timestamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    symbols = mobile/'build/symbols/android-arm64'/timestamp
    compact_flag = 'true' if args.legacy_compact_apk else 'false'
    subprocess.run([
        'flutter', 'build', 'apk', '--release', '--target-platform', 'android-arm64',
        '--split-per-abi', f'--split-debug-info={symbols}',
        '--android-project-arg=dytavaPaddleOcr=false',
        f'--android-project-arg=dytavaCompactApk={compact_flag}',
    ], cwd=mobile, check=True)
    current = inspect(apk)
    if current['abis'] != ['arm64-v8a'] or current['experimental_components_present']:
        raise RuntimeError('Unexpected ABI or experimental OCR components in default APK')
    if any(item['path'].endswith('/libsqlite3.so') for item in current['native_libraries']):
        raise RuntimeError('Unused libsqlite3.so should be excluded from Android APK')
    expected_method = zipfile.ZIP_DEFLATED if args.legacy_compact_apk else zipfile.ZIP_STORED
    if not current['native_libraries'] or any(
            item['zip_method'] != expected_method for item in current['native_libraries']):
        raise RuntimeError(f'Unexpected native library compression method (expected {expected_method})')
    symbol_files = sorted(symbols.glob('*.symbols'))
    if not symbol_files:
        raise RuntimeError('Matching Dart symbols were not generated')
    old_libraries = {item['path']: item for item in previous['native_libraries']} if previous else {}
    unchanged_native = {item['path']: item['sha256'] == old_libraries[item['path']]['sha256']
                        for item in current['native_libraries'] if item['path'] in old_libraries
                        and not item['path'].endswith('/libapp.so')}
    changed_assets = sorted(name for name, digest in current['assets'].items()
                            if previous and previous['assets'].get(name) != digest)
    removed_assets = sorted(set(previous['assets']) - set(current['assets'])) if previous else []
    symbol_archive = apk.with_name('app-arm64-v8a-release-symbols.zip')
    with zipfile.ZipFile(symbol_archive, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in symbol_files:
            archive.write(path, path.name)
        archive.writestr('build.json', json.dumps({'apk_sha256': current['sha256'],
                                                  'created_utc': timestamp}, indent=2))
    has_release_keystore = (mobile/'android/key.properties').exists()
    report = {
        'created_utc': timestamp, 'application_id': 'app.dytava.mobile', 'apk': str(apk), 'bytes': current['bytes'],
        'decimal_mb': round(current['bytes']/1_000_000, 3),
        'uncompressed_bytes': current['uncompressed_bytes'],
        'uncompressed_decimal_mb': round(current['uncompressed_bytes']/1_000_000, 3),
        'native_bytes': current['native_bytes'],
        'legacy_compact_apk': args.legacy_compact_apk,
        'sha256': current['sha256'],
        'budget_mb': args.max_mb, 'within_budget': current['bytes'] <= args.max_mb*1_000_000,
        'previous_apk_bytes': previous['bytes'] if previous else None,
        'previous_apk_sha256': previous['sha256'] if previous else None,
        'abis': current['abis'], 'native_libraries': current['native_libraries'],
        'unchanged_third_party_native_contents': unchanged_native,
        'changed_assets': changed_assets, 'removed_assets': removed_assets,
        'experimental_components_present': current['experimental_components_present'],
        'symbols_archive': {'path': str(symbol_archive), 'sha256': sha256(symbol_archive.read_bytes())},
        'symbol_files': [{'path': str(path), 'bytes': path.stat().st_size,
                          'sha256': sha256(path.read_bytes())} for path in symbol_files],
        'signing': (
            'Production release keystore (mobile/android/key.properties)'
            if has_release_keystore else
            'Debug signing fallback (coursework evaluation; mobile/android/key.properties not configured)'
        ),
        'tradeoff': (
            'Smaller APK download; native libraries extracted on install (higher installed storage).'
            if args.legacy_compact_apk else
            'Native libraries memory-mapped directly from APK (zero extracted .so copy on disk; lower installed storage).'
        ),
    }
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    print(json.dumps({key: report[key] for key in ['decimal_mb', 'uncompressed_decimal_mb', 'within_budget', 'sha256']}))
    # Content differences are evidence, not a permanent dependency freeze:
    # later intentional SDK/asset updates may legitimately differ from the APK
    # left by a previous build, including an experimental model build.
    return 0 if report['within_budget'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
