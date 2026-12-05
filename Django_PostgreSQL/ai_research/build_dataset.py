"""
Tạo bộ dữ liệu 8 nhãn: dữ liệu mô phỏng + (tùy chọn) ViHSD.

    cd Django_PostgreSQL
    venv/bin/python ai_research/build_dataset.py                 # mặc định 600 câu/nhãn
    venv/bin/python ai_research/build_dataset.py --per-label 1000 --seed 7

Kết quả (cột: id, text, label, source, template_id, split):
    ai_research/data/processed/synthetic.csv   - dữ liệu mô phỏng (commit lên repo)
    ai_research/data/processed/vihsd.csv       - phần ViHSD (gitignore: không phân phối lại dữ liệu gốc)

Chia train/dev/test THEO HỌ MẪU (template_id) để tránh rò rỉ: câu trong test được
sinh từ khung câu mô hình chưa thấy khi train.

ViHSD (uitnlp/vihsd trên HuggingFace) cần đăng nhập và chấp nhận điều khoản. Khi đã có
quyền, chạy ai_research/download_vihsd.py rồi chạy lại script này; dữ liệu ViHSD được
ánh xạ CLEAN->normal, OFFENSIVE->insult, HATE->hate_speech và giữ nguyên split gốc.
"""
import argparse
import csv
import random
import re
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))  # để import ai_engine.services.* (không cần Django)

from ai_engine.services.labels import LABEL_CODES  # noqa: E402
from ai_engine.services.preprocess import strip_accents  # noqa: E402
from synthetic_templates import PREFIXES, SLOTS, TEMPLATES  # noqa: E402

RAW_VIHSD = HERE / "data" / "raw" / "vihsd"
PROCESSED = HERE / "data" / "processed"
OUT_SYNTHETIC = PROCESSED / "synthetic.csv"
OUT_VIHSD = PROCESSED / "vihsd.csv"
FIELDS = ["id", "text", "label", "source", "template_id", "split"]


def write_csv(path, rows, start_id=0):
    with path.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=FIELDS, lineterminator="\n")
        w.writeheader()
        for i, r in enumerate(rows):
            w.writerow({"id": start_id + i, **r})

TEEN = [("không", ["k", "ko", "hok", "kh"]), ("được", ["dc", "đc"]), ("mày", ["m", "mài"]),
        ("gì", ["j", "gì"]), ("với", ["vs"]), ("rồi", ["r", "ròi"]), ("biết", ["bít", "bik"]),
        ("tao", ["t", "tau"]), ("bạn", ["bn", "b"]), ("người", ["ng"])]
EMOJI = {
    "threat": ["😡", "🔪", "👊", "😤"], "insult": ["🤡", "😒", "🙄"], "body_shaming": ["🐷", "😂", "🤣"],
    "social_exclusion": ["🙄", "😏"], "hate_speech": ["🤮", "😒"], "self_harm": ["😞", "💔", "😭"],
    "cyberbullying": ["😢", "📸"], "normal": ["😄", "👍", "❤️", "😂"],
}
_SLOT = re.compile(r"\{(\w+)\}")


def fill(template: str, rng: random.Random) -> str:
    return _SLOT.sub(lambda m: rng.choice(SLOTS[m.group(1)]), template)


def noisy(text: str, label: str, rng: random.Random) -> str:
    """Mô phỏng văn bản mạng: teencode, bỏ dấu, emoji, kéo dài chữ, viết thường."""
    if rng.random() < 0.25:
        for word, subs in TEEN:
            if word in text and rng.random() < 0.7:
                text = re.sub(rf"(?<!\w){word}(?!\w)", rng.choice(subs), text)
    if rng.random() < 0.5:
        text = text.lower()
    if rng.random() < 0.15:
        text = strip_accents(text)
    if rng.random() < 0.08:
        text = re.sub(r"(\w)(\W*)$", lambda m: m.group(1) * rng.randint(3, 6) + m.group(2), text)
    if rng.random() < 0.12:
        text = f"{text} {rng.choice(EMOJI[label])}"
    if rng.random() < 0.3:
        text = text.rstrip(".!?") + rng.choice([".", "!", "!!", "..."])
    return text


def split_templates(n: int, rng: random.Random):
    idx = list(range(n))
    rng.shuffle(idx)
    n_test = max(2, round(n * 0.15))
    n_dev = max(2, round(n * 0.15))
    return {i: ("test" if k < n_test else "dev" if k < n_test + n_dev else "train")
            for k, i in enumerate(idx)}


def build_synthetic(per_label: int, seed: int):
    rng = random.Random(seed)
    rows = []
    for label in LABEL_CODES:
        templates = TEMPLATES[label]
        splits = split_templates(len(templates), rng)
        per_template = -(-per_label // len(templates))
        for t_idx, tpl in enumerate(templates):
            seen, attempts = set(), 0
            while len(seen) < per_template and attempts < per_template * 20:
                attempts += 1
                text = noisy(rng.choice(PREFIXES) * (label != "normal") + fill(tpl, rng), label, rng)
                if text not in seen:
                    seen.add(text)
                    rows.append({"text": text, "label": label, "source": "synthetic",
                                 "template_id": f"{label}-{t_idx:02d}", "split": splits[t_idx]})
    return rows


VIHSD_MAP = {0: "normal", 1: "insult", 2: "hate_speech",
             "CLEAN": "normal", "OFFENSIVE": "insult", "HATE": "hate_speech"}


def load_vihsd(max_per_label: int, seed: int):
    if not RAW_VIHSD.exists():
        return []
    rng = random.Random(seed)
    rows = []
    for split, fname in [("train", "train.csv"), ("dev", "dev.csv"), ("test", "test.csv")]:
        path = RAW_VIHSD / fname
        if not path.exists():
            continue
        with path.open(encoding="utf-8") as f:
            reader = csv.DictReader(f)
            text_col = next(c for c in ("free_text", "text", "comment") if c in reader.fieldnames)
            label_col = next(c for c in ("label_id", "label") if c in reader.fieldnames)
            by_label = {}
            for r in reader:
                raw = r[label_col].strip()
                key = int(raw) if raw.isdigit() else raw.upper()
                if key in VIHSD_MAP and r[text_col].strip():
                    by_label.setdefault(VIHSD_MAP[key], []).append(r[text_col].strip())
        cap = max_per_label if split == "train" else max(1, max_per_label // 4)
        for label, texts in by_label.items():
            rng.shuffle(texts)
            rows += [{"text": t, "label": label, "source": "vihsd", "template_id": "", "split": split}
                     for t in texts[:cap]]
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--per-label", type=int, default=600)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--vihsd-max-per-label", type=int, default=3000,
                    help="Giới hạn số câu ViHSD mỗi nhãn ở tập train (tránh lấn át dữ liệu học đường)")
    args = ap.parse_args()

    synthetic = build_synthetic(args.per_label, args.seed)
    vihsd = load_vihsd(args.vihsd_max_per_label, args.seed)
    PROCESSED.mkdir(parents=True, exist_ok=True)
    write_csv(OUT_SYNTHETIC, synthetic)
    if vihsd:
        write_csv(OUT_VIHSD, vihsd, start_id=len(synthetic))
    elif OUT_VIHSD.exists():
        OUT_VIHSD.unlink()
    rows = synthetic + vihsd

    counts = Counter((r["split"], r["source"], r["label"]) for r in rows)
    print(f"Đã ghi {len(synthetic)} câu mô phỏng vào {OUT_SYNTHETIC.relative_to(HERE.parent)}"
          + (f" và {len(vihsd)} câu ViHSD vào {OUT_VIHSD.relative_to(HERE.parent)}" if vihsd else ""))
    for split in ("train", "dev", "test"):
        line = ", ".join(f"{lab}={sum(v for (s, _, l), v in counts.items() if s == split and l == lab)}"
                         for lab in LABEL_CODES)
        print(f"  {split:5s}: {line}")
    if not any(r["source"] == "vihsd" for r in rows):
        print("  (chưa có ViHSD - xem ai_research/download_vihsd.py)")


if __name__ == "__main__":
    main()
