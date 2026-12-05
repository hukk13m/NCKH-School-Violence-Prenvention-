"""Chỉ số đánh giá theo mục 7.4 của đề tài."""
import numpy as np
from sklearn.metrics import (accuracy_score, average_precision_score, confusion_matrix,
                             f1_score, precision_recall_fscore_support, roc_auc_score)
from sklearn.preprocessing import label_binarize

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from ai_engine.services.labels import DANGEROUS, LABEL_CODES, SEVERITY  # noqa: E402

SEV = np.array([SEVERITY[c] for c in LABEL_CODES])


def expected_calibration_error(y_true, proba, n_bins=10):
    conf = proba.max(axis=1)
    correct = (proba.argmax(axis=1) == y_true).astype(float)
    bins = np.linspace(0, 1, n_bins + 1)
    ece = 0.0
    for lo, hi in zip(bins[:-1], bins[1:]):
        m = (conf > lo) & (conf <= hi)
        if m.any():
            ece += m.mean() * abs(correct[m].mean() - conf[m].mean())
    return float(ece)


def evaluate(y_true, proba, pred=None) -> dict:
    """
    y_true: mảng id nhãn; proba: (n, 8) xác suất theo thứ tự LABEL_CODES.
    pred: nhãn dự đoán (mặc định argmax; truyền vào khi dùng ngưỡng nguy hiểm).
    """
    y_true = np.asarray(y_true)
    pred = proba.argmax(axis=1) if pred is None else np.asarray(pred)
    k = len(LABEL_CODES)
    labels = list(range(k))
    present = sorted(set(y_true))

    p, r, f, s = precision_recall_fscore_support(y_true, pred, labels=labels, zero_division=0)
    per_class = {LABEL_CODES[i]: {"precision": float(p[i]), "recall": float(r[i]), "f1": float(f[i]),
                                  "support": int(s[i])} for i in labels}

    y_bin = label_binarize(y_true, classes=labels)
    try:
        auroc = float(roc_auc_score(y_bin[:, present], proba[:, present], average="macro"))
    except ValueError:
        auroc = float("nan")
    auprc = float(average_precision_score(y_bin[:, present], proba[:, present], average="macro"))

    # Nhóm nguy hiểm: bỏ sót = ca nguy hiểm bị dự đoán thành nhãn không nguy hiểm
    dang_ids = [LABEL_CODES.index(c) for c in DANGEROUS]
    is_dang = np.isin(y_true, dang_ids)
    pred_dang = np.isin(pred, dang_ids)
    # nan khi tập không có ca nguy hiểm (ví dụ ViHSD) - tránh báo 0.0 gây hiểu nhầm
    fnr_dangerous = float((is_dang & ~pred_dang).sum() / is_dang.sum()) if is_dang.any() else float("nan")
    # Báo động nhầm: ca KHÔNG nguy hiểm bị dự đoán thành nguy hiểm
    fpr_dangerous = float((~is_dang & pred_dang).sum() / max((~is_dang).sum(), 1))

    # Nhị phân có hại / bình thường dựa trên T = kỳ vọng severity (đúng cách engine dùng)
    t_score = proba @ SEV
    harmful = (y_true != LABEL_CODES.index("normal")).astype(int)
    try:
        harmful_auroc = float(roc_auc_score(harmful, t_score))
    except ValueError:
        harmful_auroc = float("nan")

    return {
        "accuracy": float(accuracy_score(y_true, pred)),
        "macro_f1": float(f1_score(y_true, pred, labels=present, average="macro", zero_division=0)),
        "weighted_f1": float(f1_score(y_true, pred, average="weighted", zero_division=0)),
        "macro_auroc": auroc,
        "macro_auprc": auprc,
        "fnr_dangerous": fnr_dangerous,
        "fpr_dangerous": fpr_dangerous,
        "fnr_per_dangerous_class": {c: (float(1 - per_class[c]["recall"]) if per_class[c]["support"] else float("nan"))
                                    for c in sorted(DANGEROUS)},
        "ece": expected_calibration_error(y_true, proba),
        "harmful_auroc_T": harmful_auroc,
        "per_class": per_class,
        "confusion_matrix": confusion_matrix(y_true, pred, labels=labels).tolist(),
    }
