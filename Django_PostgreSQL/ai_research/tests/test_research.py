"""Chạy: venv/bin/python -m unittest discover ai_research/tests"""
import sys
import unittest
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(HERE.parent), str(HERE)]

import build_dataset  # noqa: E402
from metrics import evaluate, expected_calibration_error  # noqa: E402


class DatasetTests(unittest.TestCase):
    def test_no_template_leakage_and_all_labels(self):
        rows = build_dataset.build_synthetic(per_label=80, seed=1)
        by_tpl = {}
        for r in rows:
            by_tpl.setdefault(r["template_id"], set()).add(r["split"])
        self.assertTrue(all(len(s) == 1 for s in by_tpl.values()), "một họ mẫu nằm ở nhiều split")
        for split in ("train", "dev", "test"):
            labels = {r["label"] for r in rows if r["split"] == split}
            self.assertEqual(len(labels), 8, split)

    def test_deterministic(self):
        a = build_dataset.build_synthetic(per_label=40, seed=3)
        b = build_dataset.build_synthetic(per_label=40, seed=3)
        self.assertEqual(a, b)


class MetricTests(unittest.TestCase):
    def test_perfect_predictions(self):
        y = np.arange(8).repeat(3)
        proba = np.eye(8)[y]
        m = evaluate(y, proba)
        self.assertEqual(m["macro_f1"], 1.0)
        self.assertEqual(m["fnr_dangerous"], 0.0)
        self.assertAlmostEqual(m["ece"], 0.0)

    def test_ece_overconfident(self):
        y = np.array([0, 1, 0, 1])
        proba = np.array([[0.99, 0.01]] * 4)
        self.assertAlmostEqual(expected_calibration_error(y, proba), 0.49, places=2)


if __name__ == "__main__":
    unittest.main()
