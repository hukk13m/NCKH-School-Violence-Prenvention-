"""
Cảnh báo tức thì khi nhận báo cáo: từ khóa nguy hiểm hoặc SOS (ai_engine/keywords.py) -> báo ngay cho
người cần biết, không chờ Qwen (khoảng 20-30 giây). Theo cách làm của nhóm (NCKH...--Nhan, services/notify.py).
"""
from cases.choices import LEVEL_RANK
from communications import notify

from .keywords import RULE_NAMES, KeywordResult


def instant_alert(case, kw: KeywordResult) -> list:
    """Nâng mức xử lý của vụ lên mức tối thiểu theo luật và gửi thông báo nếu mức đó là Cao / Khẩn cấp."""
    level = kw.min_level
    if level not in notify.ALERT_LEVELS:
        return []
    if LEVEL_RANK[level] > LEVEL_RANK[case.priority]:
        case.priority = level
        case.save(update_fields=["priority"])
    reasons = "; ".join(RULE_NAMES.get(r, r) for r in kw.rules)
    return notify.alert(case, level, f"Có dấu hiệu nguy hiểm ({reasons}). AI đang phân tích thêm.")
