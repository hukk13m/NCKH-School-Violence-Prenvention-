import logging

import requests
from django.conf import settings

from cases.choices import LEVEL_RANK

from .explain import STEP, level_for, weighted_score

logger = logging.getLogger(__name__)


def analyze_case_risk(text: str, frequency_count: int = 1, history_count: int = 0,
                      timeout: float = 8.0, keyword_score: float | None = None,
                      min_level: str | None = None, min_level_reasons: list[str] | None = None) -> dict:
    """
    Gọi server AI (POST /analyze). Server không phản hồi thì trả kết quả dự phòng.
    keyword_score: K từ từ điển từ khóa; min_level / min_level_reasons: mức tối thiểu theo luật (SOS, từ khóa).
    """
    reasons = list(min_level_reasons or [])
    try:
        response = requests.post(
            f"{settings.SVPS_API_URL}/analyze",
            headers={"X-API-Key": settings.SVPS_API_KEY},
            json={
                "text": text or "",
                "frequency_count": max(1, int(frequency_count or 1)),
                "history_count": max(0, int(history_count or 0)),
                "keyword_score": keyword_score,
                "min_level": min_level,
                "min_level_reasons": reasons,
            },
            timeout=timeout
        )
        if response.status_code == 200:
            return response.json()
        else:
            logger.warning("SVPS Risk API trả về mã %s: %s", response.status_code, response.text[:300])
    except Exception as e:
        logger.warning("Không gọi được SVPS Risk API tại %s: %s. Dùng kết quả dự phòng.", settings.SVPS_API_URL, e)

    # Kết quả dự phòng khi server AI không phản hồi: T, S trung tính; K (từ khóa), F, H và luật nâng mức tính thật
    f = min(frequency_count * STEP, 1.0)
    h = min(history_count * STEP, 1.0)
    t = s = 0.50
    k = 0.50 if keyword_score is None else keyword_score
    score = weighted_score(t, s, k, f, h)
    level = level_for(score)
    if min_level in LEVEL_RANK and LEVEL_RANK[min_level] > LEVEL_RANK[level]:
        level = min_level

    return {
        "T": t,
        "S": s,
        "K": k,
        "F": f,
        "H": h,
        "risk_score": score,
        "risk_level_code": level,
        "escalated_by": reasons,
        "category": None,  # chưa phân loại: AI không phản hồi
        "model_version": "fallback-rule-v1",
        "engine": "fallback",
    }

def generate_recommendation(risk_level: str, label: str, risk_score: float) -> str:
    """
    Khuyến nghị xử lý theo mức nguy cơ. risk_level là mã (low/medium/high/critical);
    label là tên loại hành vi để hiển thị.
    """
    s_label = (label or "hành vi vi phạm").lower()
    if risk_level == "critical" or risk_score >= 0.80:
        return f"[KHẨN CẤP - Điểm: {risk_score:.2f}] Phát hiện dấu hiệu {s_label} mức độ nghiêm trọng. Đội An ninh và Cố vấn học tập cần lập tức can thiệp và bảo vệ an toàn cho học sinh."
    elif risk_level == "high" or risk_score >= 0.65:
        return f"[NGUY CƠ CAO - Điểm: {risk_score:.2f}] Ghi nhận dấu hiệu {s_label}. Đề nghị Cố vấn học tập và Phòng Công tác Sinh viên (CTSV) gặp trực tiếp sinh viên xác minh trong 24 giờ."
    elif risk_level == "medium" or risk_score >= 0.35:
        return f"[TRUNG BÌNH - Điểm: {risk_score:.2f}] Vụ việc liên quan {s_label}. Cần theo dõi diễn biến và kết nối chuyên viên tâm lý hỗ trợ giải tỏa căng thẳng nếu cần."
    else:
        return f"[MỨC ĐỘ THẤP - Điểm: {risk_score:.2f}] Phản ánh {s_label} chưa có dấu hiệu nguy hiểm tức thời. Hồ sơ đã được lưu trữ vào hệ thống theo dõi định kỳ."
