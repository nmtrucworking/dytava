#!/usr/bin/env python3
"""Run only the native OCR/structure smoke test and save inspectable evidence."""
import argparse
import base64
import json
import os
from pathlib import Path
import subprocess
import tempfile


def main():
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--output', type=Path, default=root/'research/ocr/paddle-device-evidence.json')
    args = parser.parse_args()
    subprocess.run(['python3', str(root/'mobile/tool/prepare_paddle_models.py'), '--verify-only'], check=True)
    fixture = root/'mobile/test/ocr/fixtures/spss_tables.jpg'
    with tempfile.TemporaryDirectory(prefix='dytava-paddle-') as directory:
        defines = Path(directory)/'defines.json'
        defines.write_text(json.dumps({'OCR_IMAGE_BASE64': base64.b64encode(fixture.read_bytes()).decode()}))
        env = dict(os.environ, ORG_GRADLE_PROJECT_dytavaPaddleOcr='true')
        command = ['flutter', 'test', 'integration_test/ocr_paddle_smoke_test.dart', '-d', args.device,
                   f'--dart-define-from-file={defines}', '--reporter', 'expanded']
        process = subprocess.Popen(command, cwd=root/'mobile', env=env, stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, text=True)
        evidence = {'device': args.device, 'physical_device': False if args.device.startswith('emulator-') else None,
                    'note': 'Forward-pass smoke evidence, not CER/CellEM or peak RAM acceptance.', 'models': {}}
        for line in process.stdout:
            if 'DYTAVA_PADDLE_EVIDENCE:' in line or 'DYTAVA_SLANET_EVIDENCE:' in line:
                for marker, name in [('DYTAVA_PADDLE_EVIDENCE:', 'text'), ('DYTAVA_SLANET_EVIDENCE:', 'structure')]:
                    if marker in line:
                        evidence['models'][name] = json.loads(line.split(marker, 1)[1])
                print('Collected native inference evidence.', flush=True)
            else:
                print(line, end='', flush=True)
        status = process.wait()
        evidence['exit_code'] = status
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(evidence, ensure_ascii=False, indent=2)+'\n')
        return status


if __name__ == '__main__':
    raise SystemExit(main())
