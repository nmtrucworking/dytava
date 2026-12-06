#!/usr/bin/env python3
"""Evaluate TableBench JSONL predictions against explicit cell ground truth.

Each line: {id, document_id, template_id, split, image_sha256, cells:[
 {row, column, text, row_span:1, column_span:1, numeric:false, polygon:[]}]}.
Predictions need id and cells. Missing/extra tables and cells are penalized.
No downloads, training data, or model inference are performed by this command.
"""
import argparse
import json
import unicodedata
from pathlib import Path


def load(path):
    rows = [json.loads(line) for line in Path(path).read_text().splitlines() if line.strip()]
    ids = [row['id'] for row in rows]
    if len(set(ids)) != len(ids):
        raise ValueError('Duplicate sample IDs')
    return rows


def cells(table):
    result = {}
    for cell in table.get('cells', []):
        key = (cell['row'], cell['column'])
        if key in result or min(key) < 0:
            raise ValueError('Duplicate or negative cell coordinates')
        if cell.get('row_span', 1) < 1 or cell.get('column_span', 1) < 1:
            raise ValueError('Invalid cell spans')
        if not isinstance(cell['text'], str):
            raise ValueError('Cell text must be a string, including blank cells')
        result[key] = cell
    return result


def audit(rows):
    """Group identities must not cross train/validation/test boundaries."""
    groups = {}
    for row in rows:
        split = row['split']
        if split not in ('train', 'validation', 'test'):
            raise ValueError('Invalid dataset split')
        for field in ('document_id', 'template_id', 'image_sha256'):
            value = row[field]
            if not value:
                raise ValueError(f'Missing {field}')
            key = (field, value)
            previous = groups.setdefault(key, split)
            if previous != split:
                raise ValueError(f'Data leakage across splits: {field}={value}')
        cells(row)


def distance(a, b):
    previous = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        current = [i]
        for j, cb in enumerate(b, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (ca != cb)))
        previous = current
    return previous[-1]


def nfc(value):
    return unicodedata.normalize('NFC', value)


def f1(expected, predicted):
    if not expected and not predicted:
        return None  # no evidence for this category
    return 2 * len(expected & predicted) / (len(expected) + len(predicted))


def evaluate(ground_truth, predictions):
    expected = {row['id']: row for row in ground_truth}
    actual = {row['id']: row for row in predictions}
    exact = total = numeric_total = numeric_exact = chars = edits = whole = 0
    provenance = predicted_count = 0
    expected_blank, predicted_blank, expected_merged, predicted_merged = set(), set(), set(), set()
    for sample_id in expected.keys() | actual.keys():
        gt = cells(expected.get(sample_id, {}))
        pred = cells(actual.get(sample_id, {}))
        correct_table = sample_id in expected and sample_id in actual
        for address in gt.keys() | pred.keys():
            g, p = gt.get(address), pred.get(address)
            gtext = nfc(g['text']) if g else ''
            ptext = nfc(p['text']) if p else ''
            same = g is not None and p is not None and gtext == ptext
            same_span = g is not None and p is not None and (
                g.get('row_span', 1), g.get('column_span', 1)) == (
                p.get('row_span', 1), p.get('column_span', 1))
            exact += same
            total += 1
            correct_table &= same and same_span
            chars += len(gtext)
            edits += distance(gtext, ptext)
            if g and g.get('numeric', False):
                numeric_total += 1
                numeric_exact += same
            key = (sample_id, *address)
            if g and gtext == '':
                expected_blank.add(key)
            if p and ptext == '':
                predicted_blank.add(key)
            for cell, target in ((g, expected_merged), (p, predicted_merged)):
                if cell and (cell.get('row_span', 1) > 1 or cell.get('column_span', 1) > 1):
                    target.add((*key, cell.get('row_span', 1), cell.get('column_span', 1)))
            if p:
                predicted_count += 1
                polygon = p.get('polygon', [])
                provenance += len(polygon) >= 4
        whole += correct_table
    return {
        'tables_expected': len(expected), 'tables_predicted': len(actual),
        'cell_exact_match': exact / total if total else None,
        'numeric_cell_exact_match': numeric_exact / numeric_total if numeric_total else None,
        'character_error_rate': edits / chars if chars else None,
        'whole_table_exact_match': whole / len(expected) if expected else None,
        'blank_cell_f1': f1(expected_blank, predicted_blank),
        'merged_cell_f1': f1(expected_merged, predicted_merged),
        'provenance_polygon_coverage': provenance / predicted_count if predicted_count else None,
        'note': 'NFC only; no numeric coercion. GriTS and device metrics require external measured evidence.',
    }


def pareto(configurations):
    """Maximize CellEM; minimize measured latency, RAM and APK bytes."""
    keys = ('latency_ms', 'ram_bytes', 'apk_bytes')
    def dominates(a, b):
        no_worse = a['cell_exact_match'] >= b['cell_exact_match'] and all(a[k] <= b[k] for k in keys)
        better = a['cell_exact_match'] > b['cell_exact_match'] or any(a[k] < b[k] for k in keys)
        return no_worse and better
    return [b for b in configurations if not any(dominates(a, b) for a in configurations)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ground_truth')
    parser.add_argument('predictions')
    parser.add_argument('--split', choices=['train', 'validation', 'test'], default='test')
    parser.add_argument('--output')
    args = parser.parse_args()
    truth, predictions = load(args.ground_truth), load(args.predictions)
    audit(truth)
    result = evaluate([row for row in truth if row['split'] == args.split], predictions)
    output = json.dumps(result, ensure_ascii=False, indent=2)
    if args.output:
        Path(args.output).write_text(output + '\n')
    print(output)


if __name__ == '__main__':
    main()
