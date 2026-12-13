"""
Công thức điểm nguy cơ và lời giải thích từng thành phần (dùng chung cho admin, serializer, kết quả dự phòng).

Trọng số và ngưỡng phải khớp svps_model_pack/svps_config.json (nguồn gốc của công thức là server AI;
ở đây chỉ để hiển thị và tính kết quả dự phòng khi server AI không phản hồi).
"""
from dataclasses import dataclass

from cases.choices import Level

WEIGHTS = {"T": 0.35, "S": 0.20, "K": 0.15, "F": 0.15, "H": 0.15}
# (điểm tối thiểu, mức) xếp từ cao xuống thấp
THRESHOLDS = [(0.80, Level.CRITICAL), (0.65, Level.HIGH), (0.35, Level.MEDIUM), (0.0, Level.LOW)]
STEP = 0.2  # F = min(số vụ × 0.2, 1), H = min(số báo cáo trước × 0.2, 1)


def level_for(score: float) -> str:
    for minimum, level in THRESHOLDS:
        if score >= minimum:
            return level
    return Level.LOW


def weighted_score(T: float, S: float, K: float, F: float, H: float) -> float:
    return round(WEIGHTS["T"] * T + WEIGHTS["S"] * S + WEIGHTS["K"] * K
                 + WEIGHTS["F"] * F + WEIGHTS["H"] * H, 3)


@dataclass(frozen=True)
class Component:
    key: str          # T, S, K, F, H
    field: str        # tên cột trong AIResult
    name: str
    value: float
    weight: float
    tone: str         # ok | warn | danger  (màu hiển thị)
    explanation: str

    @property
    def contribution(self) -> float:
        return round(self.weight * self.value, 4)


def _tone(value: float, warn: float, danger: float) -> str:
    return "danger" if value >= danger else "warn" if value >= warn else "ok"


def _count(value: float) -> int:
    return int(round(value / STEP)) if value > 0 else 0


def _context_texts(result, F: float, H: float):
    """Lời giải thích F/H theo cách xác định vụ liên quan (ai_engine/context.py)."""
    from .context import BASIS_LABELS, FREQ_WINDOW_DAYS, NONE

    f_n, h_n = _count(F), _count(H)
    basis = getattr(result, "context_basis", "") or ""
    if not basis:  # kết quả tính trước khi có trường nạn nhân / người bị phản ánh
        return (f"(Cách tính cũ) Có {max(f_n - 1, 0)} vụ khác cùng địa điểm trong 30 ngày trước vụ này: "
                f"F = min({f_n} × {STEP}, 1) = {F}.",
                f"(Cách tính cũ) Người báo đã gửi {h_n} báo cáo trước đó: H = min({h_n} × {STEP}, 1) = {H}.",
                "Tần suất địa điểm (F)", "Lịch sử người báo (H)")
    if basis == NONE:
        return (f"Vụ không ghi đối tượng, lớp hay địa điểm nên chỉ tính riêng vụ này: F = {F}.",
                "Không có căn cứ để tìm vụ trước đó: H = 0.",
                "Tần suất vụ liên quan (F)", "Lịch sử vụ liên quan (H)")
    label = BASIS_LABELS.get(basis, basis)
    return (f"Có {max(f_n - 1, 0)} vụ khác {label} trong {FREQ_WINDOW_DAYS} ngày gần nhất: "
            f"F = min({f_n} × {STEP}, 1) = {F}.",
            f"Có {h_n} vụ {label} xảy ra trước đó: H = min({h_n} × {STEP}, 1) = {H}.",
            "Tần suất vụ liên quan (F)", "Lịch sử vụ liên quan (H)")


# Tên cờ của AI (svps_config.json) và luật nâng mức của backend (ai_engine/keywords.py)
FLAG_NAMES = {"tu_hai": "AI: nguy cơ tự hại", "nguy_hiem_tuc_thoi": "AI: nguy hiểm tức thời", "vu_khi": "AI: có vũ khí"}


def escalation_names(codes) -> list[str]:
    from .keywords import RULE_NAMES
    return [FLAG_NAMES.get(c) or RULE_NAMES.get(c) or c for c in codes or []]


def keyword_text(highlights: list, K: float) -> str:
    from .keywords import CATEGORY_VI, CONTEXT_CATEGORY
    scored = [h for h in highlights if h["category"] != CONTEXT_CATEGORY]
    if not scored:
        return f"Từ điển từ khóa không tìm thấy cụm từ nguy cơ nào: K = {K}."
    found = "; ".join(f"\"{h['phrase']}\" ({CATEGORY_VI.get(h['category'], h['category'])}, {h['weight']})"
                      for h in scored[:5])
    return (f"Từ điển từ khóa tìm thấy: {found}. K = trọng số cao nhất, cộng 0.05 cho mỗi nhóm hành vi khác "
            f"và 0.1 nếu bạo lực / đe dọa kèm thời gian, địa điểm cụ thể = {K}.")


def components(result) -> list[Component]:
    """Năm thành phần của điểm nguy cơ kèm lời giải thích, theo engine đã tạo ra kết quả."""
    version = result.model_version or ""
    decision = version.startswith("svps-decision")   # model quyết định kiểu Jev (Qwen)
    fallback = version.startswith("fallback")
    T, S, K = result.toxicity_score, result.sentiment_score, result.keyword_score
    F, H = result.frequency_score, result.history_score

    if fallback:
        t_txt = s_txt = k_txt = "AI không phản hồi khi xử lý vụ này: giá trị trung tính 0.5 (ước lượng dự phòng)."
    elif decision:
        t_txt = (f"AI trả lời câu hỏi \"nội dung có gây hại / nguy hiểm cho người khác không\": "
                 f"xác suất \"Có\" = {T:.0%}.")
        s_txt = ("Mức nghiêm trọng kỳ vọng = Σ (xác suất AI gán cho từng loại hành vi × mức nghiêm trọng "
                 f"của loại đó) = {S:.2f}.")
        k_txt = ("0.9 nếu AI xếp vào một loại vi phạm, 0.2 nếu AI chọn \"Không vi phạm\" "
                 f"(giá trị: {K}).")
    else:  # model cũ: PhoBERT + TF-IDF
        t_txt = f"Model cũ (PhoBERT): xác suất sắc thái tiêu cực = {T:.0%}."
        s_txt = f"Model cũ (TF-IDF + hồi quy logistic): mức nghiêm trọng kỳ vọng = {S:.2f}."
        k_txt = f"Model cũ: 0.9 nếu phân loại là vi phạm, 0.2 nếu không (giá trị: {K})."

    k_name = "Có vi phạm (K)"
    if getattr(result, "keyword_version", ""):  # K từ từ điển từ khóa (ai_engine/keywords.py)
        k_name, k_txt = "Từ khóa (K)", keyword_text(result.keyword_highlights or [], K)
    elif fallback:
        k_txt = "AI không phản hồi khi xử lý vụ này: giá trị trung tính 0.5 (ước lượng dự phòng)."
    f_txt, h_txt, f_name, h_name = _context_texts(result, F, H)

    return [
        Component("T", "toxicity_score", "Mức gây hại (T)", T, WEIGHTS["T"], _tone(T, 0.5, 0.75), t_txt),
        Component("S", "sentiment_score", "Mức nghiêm trọng (S)", S, WEIGHTS["S"], _tone(S, 0.35, 0.65), s_txt),
        Component("K", "keyword_score", k_name, K, WEIGHTS["K"], _tone(K, 0.3, 0.7), k_txt),
        Component("F", "frequency_score", f_name, F, WEIGHTS["F"], _tone(F, 0.4, 0.8), f_txt),
        Component("H", "history_score", h_name, H, WEIGHTS["H"], _tone(H, 0.4, 0.8), h_txt),
    ]
