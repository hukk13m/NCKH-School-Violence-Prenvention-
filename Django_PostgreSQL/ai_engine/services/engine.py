"""
AnalysisEngine: ghép tiền xử lý + T, S, K + F, H + RiskScore thành một kết quả.
Không đụng DB - phần lưu kết quả nằm ở services/pipeline.py.
"""
import threading
from dataclasses import dataclass
from pathlib import Path

from django.conf import settings

from . import keywords, risk
from .preprocess import normalize
from .scorers import SeverityClassifier, load_sentiment

KEYWORD_VERSION = "kw-v1"
RISK_VERSION = "risk-v1"


def count_to_score(n: int) -> float:
    """0 lần -> 0.0, mỗi lần +0.2, tối đa 1.0 (giống Prototype)."""
    return min(max(n, 0) * 0.2, 1.0)


@dataclass
class AnalysisOutput:
    normalized_text: str
    parts: dict
    decision: risk.RiskDecision
    kw: keywords.KeywordResult
    label: str
    label_confidence: float
    label_probs: dict
    explanation: str
    recommendation: str
    model_version: str


class AnalysisEngine:
    def __init__(self, severity, sentiment=None):
        self.severity = severity
        self.sentiment = sentiment

    @property
    def version(self) -> str:
        sent = self.sentiment.version if self.sentiment else "no-sentiment"
        return f"{self.severity.version}|{sent}|{KEYWORD_VERSION}|{RISK_VERSION}"

    def analyze_text(self, text: str, *, frequency_count: int = 1, history_count: int = 0,
                     is_sos: bool = False, priority: str = "") -> AnalysisOutput:
        norm = normalize(text)
        sev = self.severity.predict(norm)
        kw = keywords.detect(norm)

        parts = {"T": sev.toxic_score, "K": kw.score,
                 "F": count_to_score(frequency_count), "H": count_to_score(history_count)}
        if self.sentiment is not None:
            parts["S"] = self.sentiment.negativity(norm)
        parts = {k: round(float(v), 4) for k, v in parts.items()}

        decision = risk.decide(parts, is_sos=is_sos, priority=priority, kw=kw,
                               model_danger=getattr(sev, "danger_flag", False))
        return AnalysisOutput(
            normalized_text=norm,
            parts=parts,
            decision=decision,
            kw=kw,
            label=sev.label,
            label_confidence=sev.confidence,
            label_probs=sev.probs,
            explanation=risk.explain(parts, decision, kw, sev.display or sev.label),
            recommendation=risk.ACTIONS[decision.level],
            model_version=self.version,
        )


_engine = None
_lock = threading.Lock()


def model_dir() -> Path:
    return Path(getattr(settings, "AI_MODEL_DIR", Path(settings.BASE_DIR) / "ml_models"))


def get_engine(model_dir_override=None) -> AnalysisEngine:
    """Singleton: model nặng (PhoBERT) chỉ load một lần cho cả process."""
    global _engine
    if _engine is None:
        with _lock:
            if _engine is None:
                _engine = AnalysisEngine(
                    SeverityClassifier(str(model_dir_override or model_dir()),
                                       getattr(settings, "AI_SEVERITY_MODEL", "severity_model_v2.pkl")),
                    load_sentiment() if getattr(settings, "AI_USE_SENTIMENT", True) else None,
                )
    return _engine


def set_engine(engine) -> None:
    """Dùng trong test để thay bằng engine giả."""
    global _engine
    _engine = engine
