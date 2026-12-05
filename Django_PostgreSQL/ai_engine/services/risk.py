"""
RiskScore (mục 5.2.3), ngưỡng cảnh báo và luật nâng mức (mục 5.2.4 bước 5).
Toàn bộ là hàm thuần để dễ test và làm ablation study.
"""
from dataclasses import dataclass, field

WEIGHTS = {"T": 0.35, "S": 0.20, "K": 0.15, "F": 0.15, "H": 0.15}

LEVELS = ["low", "medium", "high", "urgent"]
LEVEL_VI = {"low": "Thấp", "medium": "Trung bình", "high": "Cao", "urgent": "Khẩn cấp"}

ACTIONS = {
    "low": "Lưu hồ sơ, theo dõi thêm nếu lặp lại.",
    "medium": "Thông báo giáo viên/cố vấn: xác minh, ghi chú, yêu cầu bổ sung bằng chứng.",
    "high": "Ưu tiên xử lý trong ngày, phân công người phụ trách rõ ràng; báo phòng công tác sinh viên.",
    "urgent": "Kích hoạt quy trình can thiệp nhanh: cảnh báo đa kênh cho người trực, yêu cầu xác nhận.",
}

# priority người dùng chọn trên app -> mức tối thiểu
PRIORITY_FLOOR = {"critical": "high", "high": "medium"}


def compute_score(parts: dict, weights: dict = WEIGHTS) -> float:
    """parts: {"T","S","K","F","H"} trong [0,1]. Thành phần bị loại (ablation) => bỏ khỏi dict."""
    total_w = sum(weights[k] for k in parts)
    if total_w == 0:
        return 0.0
    # Chuẩn hóa lại theo tổng trọng số để ablation vẫn ra thang [0,1]
    return round(sum(weights[k] * parts[k] for k in parts) / total_w, 3)


def level_from_score(score: float) -> str:
    if score >= 0.80:
        return "urgent"
    if score >= 0.65:
        return "high"
    if score >= 0.35:
        return "medium"
    return "low"


def _max_level(a: str, b: str) -> str:
    return a if LEVELS.index(a) >= LEVELS.index(b) else b


@dataclass
class RiskDecision:
    score: float
    level: str
    score_level: str
    override_reasons: list = field(default_factory=list)


def decide(parts: dict, *, is_sos=False, priority="", kw=None, model_danger=False) -> RiskDecision:
    """
    Điểm số luôn giữ nguyên công thức; luật chỉ nâng MỨC cảnh báo (không bao giờ hạ),
    để không bỏ sót ca nguy hiểm khi mô hình đánh giá thấp (ưu tiên giảm False Negative).
    """
    score = compute_score(parts)
    score_level = level_from_score(score)
    level, reasons = score_level, []

    def floor(min_level, reason):
        nonlocal level
        if LEVELS.index(min_level) > LEVELS.index(level):
            level = min_level
            reasons.append(reason)

    if is_sos:
        floor("urgent", "Yêu cầu SOS")
    if kw is not None:
        if kw.has_self_harm:
            floor("urgent", "Có dấu hiệu tự gây hại")
        if kw.has_imminent_harm:
            floor("high", "Đe dọa/bạo lực kèm thời gian hoặc địa điểm cụ thể")
        if kw.max_harm_weight >= 0.85:
            floor("high", "Có từ khóa bạo lực/đe dọa trực tiếp")
        if "privacy" in kw.categories and any(
            h["weight"] >= 0.85 for h in kw.highlights if h["category"] == "privacy"
        ):
            floor("high", "Đe dọa phát tán thông tin riêng tư")
    if model_danger:
        # Cờ có tỷ lệ báo nhầm cao (~30% ca có hại khác) nên chỉ bảo đảm có giáo viên xem,
        # không tự đẩy lên mức Cao - xem ai_research/README.md.
        floor("medium", "Mô hình nghi ngờ đe dọa/tự hại, cần giáo viên xem xét")
    p = (priority or "").strip().lower()
    if p in PRIORITY_FLOOR:
        floor(PRIORITY_FLOOR[p], f"Người gửi chọn mức khẩn cấp '{priority}'")

    return RiskDecision(score=score, level=_max_level(level, score_level),
                        score_level=score_level, override_reasons=reasons)


def explain(parts: dict, decision: RiskDecision, kw=None, label: str = "") -> str:
    """Giải thích ngắn cho giáo viên/quản trị viên (mục 4.3.6)."""
    from .keywords import CATEGORY_VI

    reasons = []
    if kw is not None:
        cats = [c for c in dict.fromkeys(h["category"] for h in kw.highlights) if c != "time_place"]
        if cats:
            phrases = ", ".join(f"“{h['phrase']}”" for h in kw.highlights[:3])
            reasons.append(f"phát hiện từ khóa {', '.join(CATEGORY_VI[c] for c in cats)} ({phrases})")
    if parts.get("T", 0) >= 0.6:
        reasons.append(f"mô hình phân loại nội dung nghiêm trọng{f' ({label})' if label else ''}")
    if parts.get("S", 0) >= 0.7:
        reasons.append("cảm xúc tiêu cực cao")
    if parts.get("F", 0) >= 0.4:
        reasons.append("phản ánh lặp lại trong thời gian ngắn")
    if parts.get("H", 0) >= 0.4:
        reasons.append("có lịch sử phản ánh liên quan")
    reasons += [r.lower() for r in decision.override_reasons]

    head = f"Nguy cơ {LEVEL_VI[decision.level].lower()} (RiskScore {decision.score:.2f})"
    return head + (": " + "; ".join(reasons) + "." if reasons else ": chưa phát hiện dấu hiệu nguy cơ rõ ràng.")
