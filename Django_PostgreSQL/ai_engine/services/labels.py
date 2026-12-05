"""
Bộ nhãn nội dung (mục 5.2.2 của đề tài). Dùng chung cho Django và ai_research/.

severity: trọng số nghiêm trọng của từng nhãn, dùng để tính
    T = sum_c P(c) * severity[c]
"""

LABELS = [
    # code,              tên hiển thị,              severity
    ("normal",           "Bình thường",              0.05),
    ("insult",           "Xúc phạm",                 0.45),
    ("body_shaming",     "Miệt thị ngoại hình",      0.50),
    ("social_exclusion", "Cô lập xã hội",            0.55),
    ("hate_speech",      "Kỳ thị / thù ghét",        0.60),
    ("cyberbullying",    "Bằng chứng bắt nạt mạng",  0.70),
    ("threat",           "Đe dọa",                   0.85),
    ("self_harm",        "Nguy cơ tự gây hại",       0.95),
]

LABEL_CODES = [c for c, _, _ in LABELS]
LABEL_DISPLAY = {c: d for c, d, _ in LABELS}
SEVERITY = {c: s for c, _, s in LABELS}
LABEL_TO_ID = {c: i for i, c in enumerate(LABEL_CODES)}

# Nhãn được coi là "nguy hiểm" khi đo False Negative Rate
DANGEROUS = {"threat", "self_harm"}


def display(label: str) -> str:
    return LABEL_DISPLAY.get(label, label)


DANGEROUS_IDS = [LABEL_TO_ID[c] for c in LABEL_CODES if c in DANGEROUS]


def decide_ids(proba, danger_threshold=None):
    """
    Quyết định nhãn có tính chi phí bỏ sót: nếu tổng xác suất các nhãn nguy hiểm
    (đe dọa + tự hại) >= danger_threshold thì chọn nhãn nguy hiểm có xác suất lớn nhất,
    kể cả khi nó không phải argmax. danger_threshold=None -> argmax thông thường.
    proba: mảng (n, 8) theo thứ tự LABEL_CODES.
    """
    import numpy as np

    proba = np.asarray(proba)
    pred = proba.argmax(axis=1)
    if danger_threshold is None:
        return pred
    dang = np.array(DANGEROUS_IDS)
    p_dang = proba[:, dang]
    flag = (p_dang.sum(axis=1) >= danger_threshold) & ~np.isin(pred, dang)
    pred[flag] = dang[p_dang[flag].argmax(axis=1)]
    return pred
