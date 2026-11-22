"""
SVPS RiskEngine: dùng chung cho mọi giao diện (Streamlit, Django, Flutter qua API).
Công thức và hằng số khớp Prototype.py của nhóm.

    from risk_engine import RiskEngine
    engine = RiskEngine("severity_model.pkl")      # load 1 lần, dùng lại nhiều lần
    kq = engine.analyze("Nó nói sẽ giết bạn học", frequency_count=1, history_count=0)
    print(kq["risk_score"], kq["risk_level"])

Model chỉ được load, không train lại.
Chỉ load file .pkl lấy từ nguồn tin cậy (pickle có thể chạy code khi load).
"""
import joblib

PHOBERT_NAME = "wonrax/phobert-base-vietnamese-sentiment"


def risk_level(score: float) -> str:
    # Thấp <0.35 | Trung bình 0.35-0.65 | Cao 0.65-0.80 | Khẩn cấp >=0.80
    if score >= 0.80:
        return "Khẩn cấp"
    if score >= 0.65:
        return "Cao"
    if score >= 0.35:
        return "Trung bình"
    return "Thấp"


class RiskEngine:
    def __init__(self, model_path: str = "severity_model.pkl", load_phobert: bool = True):
        bundle = joblib.load(model_path)
        self.vectorizer = bundle["vectorizer"]
        self.model = bundle["model"]
        if not hasattr(self.model, "multi_class"):
            self.model.multi_class = "auto"
        self.label_map = bundle["label_map"]
        self.severity_weights = bundle["severity_weights"]
        self.model_version = bundle.get("version", "unknown")
        self._torch = self._tok = self._bert = None
        if load_phobert:
            self._load_phobert()

    def _load_phobert(self):
        import torch
        from transformers import AutoModelForSequenceClassification, AutoTokenizer

        self._torch = torch
        self._tok = AutoTokenizer.from_pretrained(PHOBERT_NAME)
        self._bert = AutoModelForSequenceClassification.from_pretrained(PHOBERT_NAME).eval()

    def toxicity(self, text: str) -> float:
        """T: xác suất NEGATIVE của PhoBERT sentiment (index 0 = NEG)."""
        enc = self._tok(text, return_tensors="pt", truncation=True, max_length=256)
        with self._torch.no_grad():
            probs = self._torch.nn.functional.softmax(self._bert(**enc).logits, dim=-1)
        return float(probs[0][0])

    def severity(self, text: str):
        """S (liên tục) và K (cờ) từ model đã train."""
        proba = self.model.predict_proba(self.vectorizer.transform([text]))[0]
        predicted = int(proba.argmax())
        s = float(sum(p * self.severity_weights[c] for c, p in enumerate(proba)))
        k = 0.9 if predicted >= 1 else 0.2
        return s, k, predicted

    def analyze(self, text: str, frequency_count: int = 1, history_count: int = 0) -> dict:
        if not text or not text.strip():
            return {"T": 0.0, "S": 0.0, "K": 0.0, "F": 0.0, "H": 0.0,
                    "risk_score": 0.0, "risk_level": "Thấp",
                    "severity_label": "Không xác định", "model_version": self.model_version}

        clean = text.strip()
        f = min(frequency_count * 0.2, 1.0)
        h = min(history_count * 0.2, 1.0)

        # Guardrail: kiểm tra chuỗi ký tự rác / vô nghĩa (như 'ffff', 'abc', ký tự lặp)
        # Nếu không có từ khóa tiếng Việt hợp lệ trong từ điển TF-IDF (nnz == 0) hoặc quá ngắn
        tf = self.vectorizer.transform([clean])
        if tf.nnz == 0 or len(clean) < 6:
            score = round(0.15 * f + 0.15 * h, 3)
            return {
                "T": 0.0, "S": 0.0, "K": 0.0, "F": f, "H": h,
                "risk_score": score,
                "risk_level": risk_level(score),
                "severity_label": "Không liên quan",
                "model_version": self.model_version,
            }

        t = self.toxicity(clean)
        s, k, predicted = self.severity(clean)

        score = round(0.35 * t + 0.20 * s + 0.15 * k + 0.15 * f + 0.15 * h, 3)
        return {
            "T": round(t, 4), "S": round(s, 4), "K": k, "F": f, "H": h,
            "risk_score": score,
            "risk_level": risk_level(score),
            "severity_label": self.label_map[predicted],
            "model_version": self.model_version,
        }
