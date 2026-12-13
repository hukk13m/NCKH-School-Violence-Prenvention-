"""
SVPS RiskEngine: dùng chung cho mọi giao diện (Django, Flutter qua API, script đánh giá).

    from risk_engine import RiskEngine
    engine = RiskEngine()                          # engine theo biến môi trường SVPS_ENGINE (mặc định "local")
    kq = engine.analyze("Nó nói sẽ giết bạn học", frequency_count=1, history_count=0)
    print(kq["risk_score"], kq["risk_level"])

Hai engine:
  - "local"  : model quyết định chạy cục bộ (Qwen3.5 + câu hỏi trắc nghiệm), xem decision_model.py.
  - "legacy" : PhoBERT sentiment + TF-IDF/LogisticRegression (severity_model.pkl), bản cũ.
Nếu engine "local" lỗi, tự động dùng "legacy" (nếu nạp được), không rơi về điểm cố định.

Trọng số, ngưỡng, nhãn, câu hỏi, quy tắc nâng mức: nằm trong svps_config.json.
RiskScore = wT*T + wS*S + wK*K + wF*F + wH*H, sau đó áp quy tắc nâng mức (chỉ nâng, không hạ).

Chỉ load file .pkl lấy từ nguồn tin cậy (pickle có thể chạy code khi load).
"""
from __future__ import annotations

import json
import logging
import os

log = logging.getLogger("svps")

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_CONFIG = os.path.join(HERE, "svps_config.json")
DEFAULT_PKL = os.path.join(HERE, "severity_model.pkl")
PHOBERT_NAME = "wonrax/phobert-base-vietnamese-sentiment"


def confidence(probs) -> float:
    """Độ tự tin của AI vào đáp án = xác suất của nhãn được chọn (nhãn có xác suất cao nhất).
    Đây là độ chắc chắn của model, KHÔNG đảm bảo đúng; cần hiệu chỉnh trên dữ liệu thật."""
    probs = list(probs)
    return round(max(probs), 4) if probs else 0.0


def load_config(path: str | None = None) -> dict:
    with open(path or os.environ.get("SVPS_CONFIG", DEFAULT_CONFIG), encoding="utf-8") as f:
        return json.load(f)


# ---------------------------------------------------------------------- scoring
class Scorer:
    """Phần tính điểm thuần (không model): công thức, mức, quy tắc nâng mức. Đọc hết từ config."""

    def __init__(self, cfg: dict):
        self.cfg = cfg
        self.w = cfg["weights"]
        self.levels = sorted(cfg["levels"], key=lambda x: -x["min"])
        self.level_rank = {lv["name"]: i for i, lv in enumerate(reversed(self.levels))}  # Thấp=0 ... Khẩn cấp=3

    def level(self, score: float) -> str:
        for lv in self.levels:
            if score >= lv["min"]:
                return lv["name"]
        return self.levels[-1]["name"]

    def f_h(self, frequency_count: int, history_count: int) -> tuple[float, float]:
        f = min(max(frequency_count, 0) * self.cfg.get("F_step", 0.2), 1.0)
        h = min(max(history_count, 0) * self.cfg.get("H_step", 0.2), 1.0)
        return round(f, 4), round(h, 4)

    def level_name(self, code: str | None) -> str | None:
        """Mã mức (low/medium/high/critical) -> tên mức trong config; None nếu không có / không hợp lệ."""
        return next((lv["name"] for lv in self.levels if lv["code"] == code), None)

    def combine(self, T: float, S: float, K: float, F: float, H: float,
                flags: dict[str, float] | None = None, floor: tuple[str, list[str]] | None = None) -> dict:
        """floor = (tên mức tối thiểu, [mã lý do]) do hệ thống gọi đặt ra (luật từ khóa, SOS); chỉ nâng, không hạ."""
        w = self.w
        score = round(w["T"] * T + w["S"] * S + w["K"] * K + w["F"] * F + w["H"] * H, 3)
        base_level = self.level(score)
        final_level, escalated_by = base_level, []
        for rule in self.cfg.get("escalation_rules", []):
            p = (flags or {}).get(rule["flag"])
            if p is not None and p >= rule["min_prob"]:
                if self.level_rank[rule["min_level"]] > self.level_rank[final_level]:
                    final_level = rule["min_level"]
                escalated_by.append(rule["flag"])
        if floor and floor[0] in self.level_rank:
            if self.level_rank[floor[0]] > self.level_rank[final_level]:
                final_level = floor[0]
            escalated_by.extend(floor[1])
        return {"risk_score": score, "base_level": base_level,
                "risk_level": final_level, "escalated_by": escalated_by}

    def level_distribution(self, t_yes: float, cat_probs: dict[str, float], F: float, H: float,
                           flags: dict[str, float] | None = None, K: float | None = None,
                           floor: tuple[str, list[str]] | None = None) -> dict[str, float]:
        """Phân bố xác suất của MỨC NGUY CƠ (tên mức -> xác suất).

        Mức hiển thị được tính từ điểm "mềm" (T = xác suất có gây hại, S = kỳ vọng mức nghiêm trọng).
        Ở đây xét mọi tổ hợp câu trả lời "cứng" của AI: có/không gây hại x từng loại hành vi x có/không
        từng cờ, mỗi tổ hợp có xác suất = tích xác suất AI gán (coi các câu hỏi độc lập), tính mức của
        tổ hợp đó rồi cộng dồn theo mức. Xác suất của mức hiển thị = độ chắc chắn của AI về mức đó.
        Đây là độ chắc chắn của model, chưa hiệu chuẩn trên dữ liệu thật, không phải xác suất đúng.
        """
        cat = self.cfg["category_question"]
        labels, no_viol, kv = cat["labels"], cat["no_violation_label"], self.cfg["K_values"]
        flag_items = list((flags or {}).items())
        k_given = K
        dist = {lv["name"]: 0.0 for lv in self.levels}
        for t_val, p_t in ((1.0, t_yes), (0.0, 1.0 - t_yes)):
            if p_t <= 0:
                continue
            for code, p_c in cat_probs.items():
                if p_c <= 0 or code not in labels:
                    continue
                S = labels[code]["severity"]
                K = k_given if k_given is not None else (kv["no_violation"] if code == no_viol else kv["violation"])
                for mask in range(1 << len(flag_items)):
                    p, hard_flags = p_t * p_c, {}
                    for i, (name, q) in enumerate(flag_items):
                        on = bool(mask >> i & 1)
                        p *= q if on else 1.0 - q
                        hard_flags[name] = 1.0 if on else 0.0
                    if p > 0:
                        dist[self.combine(t_val, S, K, F, H, hard_flags, floor)["risk_level"]] += p
        total = sum(dist.values()) or 1.0
        return {k: round(v / total, 4) for k, v in dist.items()}


# ---------------------------------------------------------------------- engines
class LocalEngine:
    """T, S, K từ model quyết định cục bộ."""
    name = "local"

    def __init__(self, cfg: dict):
        from decision_model import LocalDecisionModel, Question
        self.cfg = cfg
        self.Question = Question
        m = dict(cfg["local_model"])
        m["name"] = os.environ.get("SVPS_LOCAL_MODEL", m["name"])  # đổi model để thử mà không sửa config
        self.model = LocalDecisionModel(m["name"], m.get("dtype", "float32"),
                                        m.get("permutations", 2), m.get("max_input_tokens", 1024),
                                        m.get("batch_size", 4), m.get("prefix_cache", True),
                                        m.get("num_threads"))
        self.version = f'{cfg.get("version", "svps-decision")}/{m["name"].split("/")[-1]}'

    def questions(self):
        Q, cfg = self.Question, self.cfg
        yes_no = [("yes", "Có"), ("no", "Không")]
        cat = cfg["category_question"]
        qs = [
            Q("T", cfg["harm_question"]["instructions"], yes_no),
            Q("category", cat["instructions"],
              [(k, f'{v["name"]}: {v["description"]}') for k, v in cat["labels"].items()]),
        ]
        qs += [Q(f"flag:{k}", v["instructions"], yes_no) for k, v in cfg.get("flag_questions", {}).items()]
        return qs

    def text_scores(self, state: dict[str, str]) -> dict:
        cfg = self.cfg
        cat = cfg["category_question"]
        labels = cat["labels"]
        answers, ms = self.model.ask(state, self.questions(), cfg.get("state_fields"))

        probs = answers["category"]
        predicted = max(probs, key=probs.get)
        S = sum(p * labels[k]["severity"] for k, p in probs.items())
        kv = cfg["K_values"]
        K = kv["no_violation"] if predicted == cat["no_violation_label"] else kv["violation"]
        flags = {k.split(":", 1)[1]: v["yes"] for k, v in answers.items() if k.startswith("flag:")}
        return {
            "T": answers["T"]["yes"], "S": S, "K": K,
            "category": predicted,
            "severity_label": labels[predicted]["name"],
            "probabilities": {k: round(p, 4) for k, p in probs.items()},  # khóa = mã nhãn
            "flags": flags,
            "latency_ms": round(ms, 1),
        }


class LegacyEngine:
    """Bản cũ: T = PhoBERT sentiment (xác suất NEG), S/K = TF-IDF + LogisticRegression."""
    name = "legacy"
    # 4 lớp của model cũ quy về mã nhãn mới ("bắt nạt tâm lý" cũ gần nhất với xuc_pham)
    CLASS_TO_CODE = {0: "khong_vi_pham", 1: "xuc_pham", 2: "de_doa", 3: "bao_luc_the_chat"}

    def __init__(self, cfg: dict, model_path: str = DEFAULT_PKL, load_phobert: bool = True):
        import joblib
        self.cfg = cfg
        bundle = joblib.load(model_path)
        self.vectorizer = bundle["vectorizer"]
        self.model = bundle["model"]
        if not hasattr(self.model, "multi_class"):  # pickle train bằng sklearn mới hơn
            self.model.multi_class = "auto"
        self.label_map = bundle["label_map"]
        self.severity_weights = bundle["severity_weights"]
        self.version = bundle.get("version", "unknown")
        self._torch = self._tok = self._bert = None
        if load_phobert:
            import torch
            from transformers import AutoModelForSequenceClassification, AutoTokenizer
            self._torch = torch
            self._tok = AutoTokenizer.from_pretrained(PHOBERT_NAME)
            self._bert = AutoModelForSequenceClassification.from_pretrained(PHOBERT_NAME).eval()

    def toxicity(self, text: str) -> float:
        if self._bert is None:
            return 0.0
        enc = self._tok(text, return_tensors="pt", truncation=True, max_length=256)
        with self._torch.no_grad():
            probs = self._torch.nn.functional.softmax(self._bert(**enc).logits, dim=-1)
        return float(probs[0][0])

    def is_unknown_text(self, text: str) -> bool:
        return self.vectorizer.transform([text]).nnz == 0

    def text_scores(self, state: dict[str, str]) -> dict:
        text = " ".join(v for v in state.values() if v)
        proba = self.model.predict_proba(self.vectorizer.transform([text]))[0]
        predicted = int(proba.argmax())
        kv = self.cfg["K_values"]
        labels = self.cfg["category_question"]["labels"]
        code = self.CLASS_TO_CODE.get(predicted, str(predicted))
        return {
            "T": self.toxicity(text),
            "S": float(sum(p * self.severity_weights[c] for c, p in enumerate(proba))),
            "K": kv["violation"] if predicted >= 1 else kv["no_violation"],
            "category": code,
            "severity_label": labels.get(code, {}).get("name", self.label_map[predicted]),
            "probabilities": {self.CLASS_TO_CODE.get(c, str(c)): round(float(p), 4) for c, p in enumerate(proba)},
            "flags": {},
        }


# ---------------------------------------------------------------------- facade
class RiskEngine:
    def __init__(self, model_path: str = DEFAULT_PKL, load_phobert: bool = True,
                 engine: str | None = None, config_path: str | None = None):
        self.cfg = load_config(config_path)
        self.scorer = Scorer(self.cfg)
        self.engine_name = (engine or os.environ.get("SVPS_ENGINE", "local")).lower()
        self._pkl, self._load_phobert = model_path, load_phobert
        self._legacy = None
        self.primary = None

        if self.engine_name == "local":
            try:
                self.primary = LocalEngine(self.cfg)
            except Exception:
                log.exception("Không nạp được engine local, chuyển sang legacy")
        if self.primary is None:
            self.primary = self._get_legacy()
        self.model_version = self.primary.version

    def warmup(self):
        """Tính sẵn KV-cache phần câu hỏi cố định để báo cáo đầu tiên không bị chậm (chỉ engine local)."""
        if isinstance(self.primary, LocalEngine):
            self.primary.model.warmup(self.primary.questions(), self.cfg.get("state_fields"))

    @property
    def engine_in_use(self) -> str:
        return self.primary.name

    def _get_legacy(self):
        if self._legacy is None:
            self._legacy = LegacyEngine(self.cfg, self._pkl, self._load_phobert)
        return self._legacy

    def analyze(self, text: str, frequency_count: int = 1, history_count: int = 0,
                extra_state: dict[str, str] | None = None, keyword_score: float | None = None,
                min_level: str | None = None, min_level_reasons: list[str] | None = None) -> dict:
        """keyword_score: K do hệ thống gọi tính bằng từ điển từ khóa (None = K theo loại hành vi AI chọn).
        min_level / min_level_reasons: mức tối thiểu (mã) và lý do từ luật của hệ thống gọi (SOS, từ khóa)."""
        F, H = self.scorer.f_h(frequency_count, history_count)
        name = self.scorer.level_name(min_level)
        floor = (name, list(min_level_reasons or [])) if name else None
        K_ext = None if keyword_score is None else round(min(max(float(keyword_score), 0.0), 1.0), 4)
        clean = (text or "").strip()
        state = {"mo_ta": clean, **(extra_state or {})}
        has_content = any((v or "").strip() for v in state.values())

        # Guardrail: rỗng / quá ngắn (hoặc, với legacy, không có từ nào trong từ điển TF-IDF)
        # -> không chạy model, chỉ tính F, H
        too_short = len(clean) < self.cfg.get("min_text_length", 6) and not extra_state
        legacy_unknown = (self.primary.name == "legacy" and has_content
                          and self.primary.is_unknown_text(" ".join(state.values())))
        if not has_content or too_short or legacy_unknown:
            r = self.scorer.combine(0.0, 0.0, K_ext or 0.0, F, H, floor=floor)
            no_viol = self.cfg["category_question"]["no_violation_label"]
            code = no_viol if has_content else None
            return {"T": 0.0, "S": 0.0, "K": K_ext or 0.0, "F": F, "H": H, **r, **self._level_codes(r),
                    "severity_label": self._label_name(code)["vi"] if code else "Không xác định",
                    "category": code,
                    "category_name": self._label_name(code) if code else {"vi": "Không xác định",
                                                                          "en": "Undetermined"},
                    "probabilities": {}, "flags": {},
                    "confidence": None, "level_confidence": None, "level_probabilities": {},
                    "needs_review": False,
                    "engine": "guardrail", "model_version": self.model_version}

        engine, scores = self.primary, None
        try:
            scores = engine.text_scores(state)
        except Exception:
            log.exception("Engine %s lỗi, thử legacy", engine.name)
            if engine.name != "legacy":
                engine = self._get_legacy()
                scores = engine.text_scores(state)
            else:
                raise

        T, S, K = (round(float(scores[k]), 4) for k in ("T", "S", "K"))
        if K_ext is not None:
            K = K_ext
        r = self.scorer.combine(T, S, K, F, H, scores.get("flags"), floor)
        conf = confidence(scores["probabilities"].values())
        dist = self.scorer.level_distribution(T, scores["probabilities"], F, H, scores.get("flags"),
                                              K_ext, floor)
        code_of = {lv["name"]: lv["code"] for lv in self.cfg["levels"]}
        level_probs = {code_of[k]: v for k, v in dist.items()}
        level_conf = dist.get(r["risk_level"], 0.0)
        level_review_below = self.cfg.get("review_level_confidence_below", 0.6)
        fq = self.cfg.get("flag_questions", {})
        flag_info = {k: {"name": fq.get(k, {}).get("name", k),          # tiếng Việt (giữ tương thích)
                         "name_en": fq.get(k, {}).get("name_en", k),
                         "prob": round(p, 4)} for k, p in scores.get("flags", {}).items()}
        out = {"T": T, "S": S, "K": K, "F": F, "H": H, **r, **self._level_codes(r),
               "severity_label": scores["severity_label"],
               "category": scores["category"],
               "category_name": self._label_name(scores["category"]),
               "probabilities": scores["probabilities"],
               "confidence": conf,                       # độ chắc về LOẠI hành vi
               "level_confidence": round(level_conf, 4),  # độ chắc về MỨC NGUY CƠ đang hiển thị
               "level_probabilities": level_probs,        # mã mức -> xác suất
               # Mục tiêu chính là mức nguy cơ: chỉ cần người duyệt khi AI không chắc về MỨC
               # (nhầm giữa hai loại hành vi cùng mức không đổi cách xử lý). review_confidence_below
               # (ngưỡng cho loại hành vi) giữ trong config để tham khảo/eval.
               "needs_review": level_conf < level_review_below,
               "flags": flag_info,
               "engine": engine.name,
               "model_version": engine.version}
        if "latency_ms" in scores:
            out["latency_ms"] = scores["latency_ms"]
        return out

    def _label_name(self, code: str | None) -> dict:
        lb = self.cfg["category_question"]["labels"].get(code or "", {})
        return {"vi": lb.get("name", code), "en": lb.get("name_en", lb.get("name", code))}

    def _level_codes(self, r: dict) -> dict:
        """Mã mức nguy cơ (low/medium/high/critical) + tên Anh, bên cạnh tên tiếng Việt cũ."""
        by_name = {lv["name"]: lv for lv in self.cfg["levels"]}
        lv = by_name.get(r["risk_level"], {})
        return {"risk_level_code": lv.get("code"),
                "risk_level_en": lv.get("name_en", r["risk_level"]),
                "base_level_code": by_name.get(r["base_level"], {}).get("code")}

    def public_config(self) -> dict:
        """Công thức, trọng số, ngưỡng, nhãn để giao diện hiển thị (không gán cứng ở Flutter/admin)."""
        c = self.cfg
        return {"version": c.get("version"), "weights": c["weights"], "levels": c["levels"],
                "labels": {k: {"name": v["name"], "name_en": v.get("name_en", v["name"]),
                               "severity": v["severity"]}
                           for k, v in c["category_question"]["labels"].items()},
                "no_violation_label": c["category_question"]["no_violation_label"],
                "flags": {k: {"name": v["name"], "name_en": v.get("name_en", v["name"])}
                          for k, v in c.get("flag_questions", {}).items()},
                "escalation_rules": c.get("escalation_rules", []),
                "engine": self.primary.name, "model_version": self.model_version}


def risk_level(score: float) -> str:
    """Giữ tương thích với code cũ."""
    return Scorer(load_config()).level(score)
