import unittest
from evaluate import evaluate, audit, pareto


class EvaluationTest(unittest.TestCase):
    def test_missing_blank_and_extra_cells_count_as_errors(self):
        truth = [{'id': 'a', 'cells': [{'row': 0, 'column': 0, 'text': '001', 'numeric': True},
                                     {'row': 0, 'column': 1, 'text': ''}]}]
        predictions = [{'id': 'a', 'cells': [{'row': 0, 'column': 0, 'text': '1'},
                                           {'row': 1, 'column': 0, 'text': 'extra'}]}]
        result = evaluate(truth, predictions)
        self.assertEqual(result['cell_exact_match'], 0)
        self.assertEqual(result['numeric_cell_exact_match'], 0)
        self.assertEqual(result['blank_cell_f1'], 0)
        self.assertEqual(result['whole_table_exact_match'], 0)
        self.assertGreater(result['character_error_rate'], 1)

    def test_cross_split_document_leakage_is_rejected(self):
        samples = [dict(id='a', document_id='doc', template_id='t1', image_sha256='h1', split='train', cells=[]),
                   dict(id='b', document_id='doc', template_id='t2', image_sha256='h2', split='test', cells=[])]
        with self.assertRaisesRegex(ValueError, 'Data leakage'):
            audit(samples)

    def test_empty_categories_are_unknown(self):
        result = evaluate([{'id': 'a', 'cells': [{'row': 0, 'column': 0, 'text': 'Đỗ'}]}],
                          [{'id': 'a', 'cells': [{'row': 0, 'column': 0, 'text': 'Đỗ'}]}])
        self.assertEqual(result['cell_exact_match'], 1)
        self.assertIsNone(result['merged_cell_f1'])
        self.assertIsNone(result['numeric_cell_exact_match'])

    def test_dominated_configurations_removed(self):
        a = dict(id='a', cell_exact_match=.99, latency_ms=500, ram_bytes=100, apk_bytes=20)
        b = dict(id='b', cell_exact_match=.98, latency_ms=600, ram_bytes=110, apk_bytes=21)
        c = dict(id='c', cell_exact_match=1, latency_ms=800, ram_bytes=100, apk_bytes=22)
        self.assertEqual([x['id'] for x in pareto([a,b,c])], ['a','c'])


if __name__ == '__main__':
    unittest.main()
