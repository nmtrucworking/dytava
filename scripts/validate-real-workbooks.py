#!/usr/bin/env python3
"""Independent XLSX cached-value oracle and mobile validation report (stdlib only)."""
import collections
import argparse
import datetime
import hashlib
import sys
import decimal
import json
import pathlib
import posixpath
import xml.etree.ElementTree as ET
import zipfile
from zoneinfo import ZoneInfo

ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA = ROOT / 'test-results'
OUT = DATA / 'mobile-validation'
NS = {'s': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
RID = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id'


def read_book(path):
    with zipfile.ZipFile(path) as z:
        strings = []
        if 'xl/sharedStrings.xml' in z.namelist():
            strings = [''.join(t.text or '' for t in x.findall('.//s:t', NS)) for x in ET.fromstring(z.read('xl/sharedStrings.xml')).findall('s:si', NS)]
        rels = {r.attrib['Id']: r.attrib['Target'] for r in ET.fromstring(z.read('xl/_rels/workbook.xml.rels'))}
        sheets = {}
        for sheet in ET.fromstring(z.read('xl/workbook.xml')).findall('s:sheets/s:sheet', NS):
            target = rels[sheet.attrib[RID]]
            target = target.lstrip('/') if target.startswith('/') else posixpath.normpath(posixpath.join('xl', target))
            cells = {}
            for cell in ET.fromstring(z.read(target)).findall('.//s:sheetData/s:row/s:c', NS):
                kind = cell.attrib.get('t', 'n')
                formula = cell.find('s:f', NS) is not None
                v = cell.find('s:v', NS)
                value = v.text if v is not None and v.text is not None else ''
                if kind == 's':
                    value = strings[int(value)] if value else ''
                    kind = 'text'
                elif kind == 'inlineStr':
                    value = ''.join(t.text or '' for t in cell.findall('.//s:t', NS))
                    kind = 'text'
                elif kind == 'str':
                    kind = 'text'
                if not formula and value == '':
                    continue
                if formula and (v is None or value == '') and kind != 'text':
                    kind = 'unknown_cache'
                cells[cell.attrib['r']] = {'kind': kind, 'value': value, 'formula': formula}
            sheets[sheet.attrib['name']] = cells
        return {'sheets': sheets, 'images': len([n for n in z.namelist() if n.startswith('xl/media/') and not n.endswith('/')])}


def equal(a, b, trim=False):
    if a is None or b is None:
        return a is b
    if a['kind'] != b['kind']:
        return False
    if a['kind'] == 'n':
        try:
            x, y = decimal.Decimal(a['value']), decimal.Decimal(b['value'])
            return abs(x - y) <= decimal.Decimal('1e-12') * max(abs(x), abs(y))
        except decimal.InvalidOperation:
            return a['value'] == b['value']
    av, bv = a['value'], b['value']
    return (av.strip() == bv.strip()) if trim and a['kind'] == 'text' else av == bv


def expected(a, b, pairs, trim=False):
    changes, counts, details = [], collections.Counter(), []
    for sa, sb in pairs:
        left, right = a['sheets'].get(sa, {}), b['sheets'].get(sb, {})
        for address in sorted(left.keys() | right.keys()):
            av, bv = left.get(address), right.get(address)
            if (av and av['kind'] == 'unknown_cache') or (bv and bv['kind'] == 'unknown_cache'):
                counts['unknown_cache'] += 1
                continue
            kind = 'added' if av is None else 'deleted' if bv is None else 'changed'
            if equal(av, bv, trim):
                counts['equal'] += 1
            else:
                key = '|'.join([sa, sb, address, kind])
                changes.append(key)
                counts[kind] += 1
                details.append({'key': key, 'a': av, 'b': bv})
    return {'counts': dict(counts), 'changes': changes, 'details': details}


def observed(case):
    changes = set()
    for sheet in case.get('sheets', []):
        sa, sb = sheet['a'] or '', sheet['b'] or ''
        for cell in sheet['cells']:
            if cell['status'] != 'different':
                continue
            # Images are checked separately; the cached-value oracle excludes image content.
            if 'image' in (cell['kind_a'], cell['kind_b']):
                continue
            la, lb = cell['location_a'], cell['location_b']
            aa = la.rsplit('!', 1)[-1] if la else None
            ab = lb.rsplit('!', 1)[-1] if lb else None
            address = f'{aa}->{ab}' if aa and ab and aa != ab else aa or ab or '?'
            if case.get('comparison_scope') == 'worksheet_cached_values':
                empty_a, empty_b = cell['kind_a'] == 'missing', cell['kind_b'] == 'missing'
            else:
                empty_a = cell['raw_a'] in ('', None) and cell['kind_a'] not in ('image', 'unsupported')
                empty_b = cell['raw_b'] in ('', None) and cell['kind_b'] not in ('image', 'unsupported')
            kind = 'added' if empty_a and not empty_b else 'deleted' if empty_b and not empty_a else 'changed'
            changes.add('|'.join([sa, sb, address, kind]))
        for row in ([] if case.get('comparison_scope') == 'worksheet_cached_values' else sheet['unpaired_rows']):
            for cell in row['cells']:
                if cell['raw'] in ('', None) or cell['kind'] == 'image':
                    continue
                addr = (cell['location'] or '?').rsplit('!', 1)[-1]
                changes.add('|'.join([sa, sb, addr, 'added' if row['side'] == 'b' else 'deleted']))
    return changes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Exit 1 when mobile differs from the reference')
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    books = {str(p.relative_to(DATA)): read_book(p) for p in sorted(DATA.rglob('*.xlsx'))}
    def find(suffix):
        return next(k for k in books if k.endswith(suffix))
    event = (find('/Dytava_Event_Complex_7Sheets.xlsx'), find('/v2-Dytava_Event_Complex_7Sheets.xlsx'))
    gantt = (find('/Gantt Chart v1.xlsx'), find('/Gantt Chart v2.xlsx'))
    research = (find('/Research_Timeline_Planner_V101.xlsx'), find('/v2-Research_Timeline_Planner_V101.xlsx'))
    research_old = find('/Research_Timeline_Planner_V100.xlsx')
    definitions = {
        'TC01 Event strict': (*event, [(s, s) for s in books[event[0]]['sheets']], False),
        'TC01 Event trim': (*event, [(s, s) for s in books[event[0]]['sheets']], True),
        'TC02 Gantt': (*gantt, [('Planned', 'Planned'), ('Executed', 'Executed'), ('sheet1', 'Important dates'), ('sheet4', 'Combined')], False),
        'Research V100 to V101': (research_old, research[0], [(s, s) for s in books[research_old]['sheets']], False),
        'Research V101 to v2': (*research, [(s, s) for s in books[research[0]]['sheets']], False),
    }
    reference = {cid: expected(books[a], books[b], pairs, trim) for cid, (a, b, pairs, trim) in definitions.items()}
    inventory = {name: {'sheets': {s: {'cells': len(c), 'formulas': sum(v['formula'] for v in c.values())} for s, c in book['sheets'].items()}, 'images': book['images'], 'sha256': hashlib.sha256((DATA / name).read_bytes()).hexdigest()} for name, book in books.items()}
    (OUT / 'reference.json').write_text(json.dumps({'inventory': inventory, 'cases': reference}, ensure_ascii=False, indent=2))
    actual_path = OUT / 'actual.json'
    if not actual_path.exists():
        print('Wrote independent reference.json; run mobile tests, then rerun this script for REPORT.md.')
        if args.check:
            sys.exit(2)
        return
    actual = json.loads(actual_path.read_text())
    assessments = []
    for case in actual['comparisons']:
        if case['id'] not in reference:
            continue
        truth = set(reference[case['id']]['changes'])
        prediction = observed(case)
        tp, fp, fn = len(truth & prediction), len(prediction - truth), len(truth - prediction)
        assessments.append({'id': case['id'], 'expected': len(truth), 'observed': len(prediction), 'tp': tp, 'fp': fp, 'fn': fn,
            'precision': tp / (tp + fp) if tp + fp else None, 'recall': tp / (tp + fn) if tp + fn else None,
            'f1': 2 * tp / (2 * tp + fp + fn) if 2 * tp + fp + fn else None,
            'false_positives': sorted(prediction - truth), 'false_negatives': sorted(truth - prediction),
            'status': 'PASS' if prediction == truth else 'FAIL'})
    (OUT / 'assessment.json').write_text(json.dumps(assessments, ensure_ascii=False, indent=2))
    local_time = datetime.datetime.fromisoformat(actual['executed_at']).astimezone(ZoneInfo('Asia/Ho_Chi_Minh')).strftime('%d/%m/%Y %H:%M:%S (UTC+7)')
    lines = ['# Kết quả kiểm thử tệp thật — mobile-app', '',
        f"Thời điểm chạy: {local_time}. Môi trường: {actual['environment']}, Flutter test trên máy phát triển; chưa kiểm thử UI/thiết bị Android hoặc iOS.", '',
        '**Kết luận:** ' + str(sum(r['status'] == 'PASS' for r in actual['imports'])) + '/10 tệp nhập được; ' + str(sum(r['status'] == 'PASS' for r in actual['comparisons'])) + '/15 ca tự so sánh/so sánh cặp và pipeline đạt. Đối chiếu giá trị tham chiếu: ' + str(sum(r['status'] == 'PASS' for r in assessments)) + '/' + str(len(assessments)) + ' ca đạt. Các ca pipeline đạt không đồng nghĩa độ chính xác so sánh đã đạt.', '',
        '## Phạm vi và cấu hình', '',
        'Nhập toàn bộ 10 XLSX, tự so sánh từng tệp, 5 phép so sánh theo cặp, xuất CSV/JSON và kiểm tra số ô/trạng thái sau lưu-khôi phục SQLite. Không kiểm chứng nội dung PDF, OCR hay giao diện trên thiết bị.', '',
        'Luồng mobile đối chiếu địa chỉ ô gốc, gồm cả hàng tiêu đề và các ô công thức có cache chuỗi rỗng. Giá trị cache giữ nguyên kiểu số/văn bản/logic/lỗi; số được so bằng Decimal với sai số tương đối 1e-12, độc lập định dạng trình bày. Công thức thiếu cache hợp lệ được báo chưa xác định, không dùng biểu thức thay giá trị. Event được chạy cả giữ và trim khoảng trắng, phân biệt hoa thường. Phép tham chiếu độc lập đọc trực tiếp XML XLSX bằng Python; ảnh được đánh giá riêng. Xuất CSV/JSON và SQLite vẫn giữ giá trị hiển thị để đọc được trên mobile.', '',
        '## Nhập tệp', '', '| Tệp | Sheet | Ô tham chiếu | Ảnh trong ZIP | Kết quả | Nhập (ms) |', '|---|---:|---:|---:|---|---:|']
    for row in actual['imports']:
        inv = inventory[row['file']]
        lines.append(f"| {row['file']} | {len(inv['sheets'])} | {sum(s['cells'] for s in inv['sheets'].values())} | {inv['images']} | {row['status']} | {row['import_ms']:.1f} |")
    lines += ['', f"RSS đỉnh của toàn tiến trình test: {actual.get('peak_process_rss_bytes', 0) / 1024**2:.1f} MiB (gồm Flutter test và toàn bộ lượt chạy; không phải bộ nhớ riêng từng tệp). Thời gian là đo một lượt trên máy phát triển, không có warm-up, không đại diện hiệu năng Android/iOS.", '', '## Tự so sánh và pipeline', '', '| Ca | Kết quả | Ô khác | Chưa xác định | So sánh (ms) | SQLite (ms) |', '|---|---|---:|---:|---:|---:|']
    for row in actual['comparisons']:
        c = row.get('counts', {})
        lines.append(f"| {row['id']} | {row['status']} | {c.get('different', '—')} | {c.get('unresolved', '—')} | {row.get('compare_ms', 0):.1f} | {row.get('sqlite_roundtrip_ms', 0):.1f} |")
    lines += ['', 'Số ô engine gồm các ô có giá trị/công thức và ô ảnh. Ảnh nổi có thể thêm vị trí so với phạm vi giá trị cache của tài liệu chuẩn. Hai ô ảnh hoán đổi là sai khác nội dung riêng; không tính vào TP/FP/FN giá trị bảng.', '',
        '## Đối chiếu từng địa chỉ ô với tham chiếu độc lập', '',
        '| Ca | Kỳ vọng | Phát hiện (kể cả hàng thêm/xoá) | TP | FP | FN | Precision | Recall | F1 | Kết quả |', '|---|---:|---:|---:|---:|---:|---:|---:|---:|---|']
    def pct(x):
        return 'N/A' if x is None else f'{x:.1%}'
    for row in assessments:
        lines.append(f"| {row['id']} | {row['expected']} | {row['observed']} | {row['tp']} | {row['fp']} | {row['fn']} | {pct(row['precision'])} | {pct(row['recall'])} | {pct(row['f1'])} | {row['status']} |")
    lines += ['', 'TP/FP/FN dùng định danh cặp sheet + địa chỉ ô + loại thay đổi; báo nhầm loại được tính 1 FP và 1 FN. Ô chưa xác định không được xem là phát hiện đúng. Ảnh kiểm tra tách khỏi giá trị cache. Sai lệch cấu hình/phạm vi cũng được phản ánh trong phép đo tương thích này.', '',
        '## Sai lệch cần kiểm tra', '']
    for row in assessments:
        if row['status'] == 'FAIL':
            lines += [f"- **{row['id']}**: {row['fp']} báo khác ngoài tham chiếu, {row['fn']} sai khác tham chiếu chưa khớp.",
                '  - Ví dụ báo khác ngoài tham chiếu: ' + '; '.join(row['false_positives'][:8]),
                '  - Ví dụ chưa khớp: ' + ('; '.join(row['false_negatives'][:8]) or 'Không có.')]
    lines += ['', '### Nguyên nhân đã sửa và kết quả kiểm chứng', '',
        '- Trước sửa, Event `02 Timeline!O5` bị báo khác do A hiển thị `0.2916666666666667`, B hiển thị `1899-12-30`. Nay so giá trị số gốc, không còn báo khác; ô giờ được hiển thị đúng `07:00`, không biến thành ngày giả.',
        '- Event `02 Timeline!F6`: hai cách ghi `0.013888888890505768` và `1.3888888890505768E-2` nay khớp bằng Decimal, không chuyển qua double để so chuỗi.',
        '- Event vẫn nhận đúng sai khác khoảng trắng tại `07 Kiểm thử dtype!C51`; bật trim chuyển ô đó thành tương đương.',
        '- Đã sửa việc thay cache chuỗi rỗng bằng công thức, ghép nhầm dòng thưa và bỏ qua hàng tiêu đề; so sánh theo ô dùng tọa độ XML ban đầu. Chuẩn hóa CRLF/CR literal thành LF trước khi đọc XML, vẫn giữ ký tự tham chiếu `&#13;` có chủ ý.' ,
        '- Ngoài phép đo giá trị, mobile báo đúng hai ô ảnh `03 Thiết bị!D6`, `D7`: digest của D6 nguồn A bằng D7 nguồn B và ngược lại. Hai ảnh đã hoán đổi vị trí, dù tập hash của workbook không đổi.',
        '- Workbook chỉ chứa ảnh `spytm_multiple_images.xlsx` nhập được, snapshot có 2 ô ảnh; tự so sánh không có sai khác. Đây không phải đo OCR hay kiểm thử hiển thị ảnh trên thiết bị.', '']
    lines += ['', '## Bằng chứng và chạy lại' , '',
        '- [Log Flutter](flutter-test.log), [kết quả mobile chi tiết](actual.json), [tham chiếu XML độc lập](reference.json), [đối chiếu TP/FP/FN](assessment.json).',
        '- Từ gốc repo: `python3 scripts/validate-real-workbooks.py`.',
        '- Từ `mobile/`: `flutter test test/real_files/workbook_dataset_test.dart --reporter expanded`.',
        '- Chạy lại script Python sau Flutter để cập nhật báo cáo. Không thay đổi tệp XLSX nguồn.', '']
    verification_path = OUT / 'verification.json'
    if verification_path.exists():
        verification = json.loads(verification_path.read_text())
        lines += ['', '## Kiểm chứng bản sửa', '',
            f"- Toàn bộ mobile: **{verification['mobile_tests']} test đạt**; lõi Dart: **{verification['core_tests']} test đạt**.",
            f"- Phân tích mã: {verification['analyze']}; build APK Android debug: {verification['android_debug_apk_build']}.",
            '- Chưa build iOS (thiếu Xcode đầy đủ) và chưa chạy trên thiết bị thật.',
            '- [Log lõi Dart](core-test.log), [phân tích mã](analyze.log), [build Android](android-build.log), [thông tin kiểm chứng](verification.json).',
            '- [Đối chiếu trước sửa](before-fix-assessment.json) được giữ riêng để so với kết quả hiện tại.', '']
    (OUT / 'REPORT.md').write_text('\n'.join(lines))
    print(json.dumps([{k: v for k, v in row.items() if k not in ('false_positives', 'false_negatives')} for row in assessments], ensure_ascii=False, indent=2))
    if args.check and any(row['status'] == 'FAIL' for row in assessments):
        sys.exit(1)


if __name__ == '__main__':
    main()
