"""
Các mô hình tính T và S. Mỗi scorer load một lần và có `version` để ghi vào ModelAudit.

  T (Toxicity/Threat)    : classifier nội dung 8 nhãn (ai_research/train_baselines.py,
                           file ml_models/severity_model_v2.pkl; thiếu thì dùng v1 4 nhãn),
                           T = kỳ vọng trọng số nghiêm trọng theo xác suất các lớp.
  S (Sentiment negativity): PhoBERT sentiment, S = P(NEG).

Ghi chú: bản trước dùng PhoBERT cho T và classifier cho S - đã đổi lại cho đúng định nghĩa
trong đề tài (mục 5.2.3).
"""
import logging
import os
from dataclasses import dataclass

from .labels import DANGEROUS

logger = logging.getLogger(__name__)

PHOBERT_NAME = "wonrax/phobert-base-vietnamese-sentiment"


@dataclass
class SeverityPrediction:
    toxic_score: float
    label: str
    confidence: float
    probs: dict
    display: str = ""
    danger_prob: float = 0.0       # P(đe dọa) + P(tự hại)
    danger_flag: bool = False      # danger_prob >= ngưỡng τ chọn khi train


class SeverityClassifier:
    def __init__(self, model_dir: str, filename: str = "severity_model_v2.pkl"):
        import joblib

        path = os.path.join(model_dir, filename)
        if not os.path.exists(path):  # chưa train v2 -> dùng model cũ
            path = os.path.join(model_dir, "severity_model.pkl")
        bundle = joblib.load(path)
        self.vectorizer = bundle["vectorizer"]
        self.model = bundle["model"]
        self.label_map = bundle["label_map"]
        self.weights = bundle["severity_weights"]
        self.version = bundle.get("version", "severity-unknown")
        # v2: label_map là mã nhãn (labels.py); v1: label_map đã là tên tiếng Việt
        self.label_display = bundle.get("label_display", {})
        # τ chọn trên dev để giảm bỏ sót ca đe dọa/tự hại (chỉ có ở bundle v2 mới)
        self.danger_threshold = bundle.get("danger_threshold")

    def predict(self, text: str) -> SeverityPrediction:
        proba = self.model.predict_proba(self.vectorizer.transform([text]))[0]
        classes = [int(c) for c in self.model.classes_]
        best = int(proba.argmax())
        danger_prob = float(sum(p for c, p in zip(classes, proba)
                                if self.label_map[c] in DANGEROUS))
        return SeverityPrediction(
            toxic_score=float(sum(p * self.weights[c] for c, p in zip(classes, proba))),
            label=self.label_map[classes[best]],  # mã nhãn, hiển thị qua label_display
            confidence=float(proba[best]),
            probs={self.label_map[c]: round(float(p), 4) for c, p in zip(classes, proba)},
            display=self.label_display.get(self.label_map[classes[best]], self.label_map[classes[best]]),
            danger_prob=danger_prob,
            danger_flag=self.danger_threshold is not None and danger_prob >= self.danger_threshold,
        )


class SentimentScorer:
    def __init__(self, name: str = PHOBERT_NAME):
        import torch
        from transformers import AutoModelForSequenceClassification, AutoTokenizer

        self.torch = torch
        self.tokenizer = AutoTokenizer.from_pretrained(name)
        self.model = AutoModelForSequenceClassification.from_pretrained(name).eval()
        id2label = {int(k): v.upper() for k, v in self.model.config.id2label.items()}
        self.neg_index = next((i for i, l in id2label.items() if l.startswith("NEG")), 0)
        self.version = name.split("/")[-1]

    def negativity(self, text: str) -> float:
        # TODO (giai đoạn 2): PhoBERT kỳ vọng văn bản đã tách từ (VnCoreNLP / pyvi).
        enc = self.tokenizer(text, return_tensors="pt", truncation=True, max_length=256)
        with self.torch.no_grad():
            probs = self.torch.nn.functional.softmax(self.model(**enc).logits, dim=-1)
        return float(probs[0][self.neg_index])


def load_sentiment():
    """PhoBERT là tùy chọn: thiếu torch/mạng thì bỏ S khỏi công thức thay vì làm hỏng cả pipeline."""
    try:
        return SentimentScorer()
    except Exception as exc:  # noqa: BLE001
        logger.warning("Không load được PhoBERT sentiment (%s). S sẽ bị bỏ khỏi RiskScore.", exc)
        return None
