import requests
import logging

logger = logging.getLogger(__name__)

SVPS_API_URL = "http://127.0.0.1:9000"

def analyze_case_risk(text: str, frequency_count: int = 1, history_count: int = 0) -> dict:
    """
    Calls the SVPS Risk API microservice via HTTP POST /analyze.
    Provides automatic graceful fallback if the AI microservice is not reachable.
    """
    try:
        response = requests.post(
            f"{SVPS_API_URL}/analyze",
            json={
                "text": text or "",
                "frequency_count": max(1, int(frequency_count or 1)),
                "history_count": max(0, int(history_count or 0))
            },
            timeout=8.0
        )
        if response.status_code == 200:
            return response.json()
        else:
            logger.warning(f"SVPS Risk API returned status {response.status_code}: {response.text}")
    except Exception as e:
        logger.warning(f"Unable to reach SVPS Risk API at {SVPS_API_URL}: {e}. Triggering fallback.")

    # Rule-based Fallback
    f = min(frequency_count * 0.2, 1.0)
    h = min(history_count * 0.2, 1.0)
    t = 0.50
    s = 0.50
    k = 0.50
    score = round(0.35 * t + 0.20 * s + 0.15 * k + 0.15 * f + 0.15 * h, 3)
    
    if score >= 0.80:
        level = "Khẩn cấp"
    elif score >= 0.65:
        level = "Cao"
    elif score >= 0.35:
        level = "Trung bình"
    else:
        level = "Thấp"

    return {
        "T": t,
        "S": s,
        "K": k,
        "F": f,
        "H": h,
        "risk_score": score,
        "risk_level": level,
        "severity_label": "Chờ xác minh",
        "model_version": "fallback-rule-v1"
    }

def generate_recommendation(risk_level: str, severity_label: str, risk_score: float) -> str:
    """
    Generates actionable intervention advice based on Explainable AI risk level.
    """
    s_label = severity_label or "hành vi vi phạm"
    if risk_level == "Khẩn cấp" or risk_score >= 0.80:
        return f"[KHẨN CẤP - Điểm: {risk_score:.2f}] Phát hiện dấu hiệu {s_label} mức độ nghiêm trọng. Đội An ninh & Cố vấn học tập cần lập tức can thiệp và bảo vệ an toàn cho học sinh."
    elif risk_level in ["Cao", "Nguy cơ cao"] or risk_score >= 0.65:
        return f"[NGUY CƠ CAO - Điểm: {risk_score:.2f}] Ghi nhận dấu hiệu {s_label}. Đề nghị Cố vấn học tập và Phòng Công tác Sinh viên (CTSV) gặp trực tiếp sinh viên xác minh trong 24 giờ."
    elif risk_level in ["Trung bình"] or risk_score >= 0.35:
        return f"[TRUNG BÌNH - Điểm: {risk_score:.2f}] Vụ việc liên quan {s_label}. Cần theo dõi diễn biến và kết nối chuyên viên tâm lý hỗ trợ giải tỏa căng thẳng nếu cần."
    else:
        return f"[MỨC ĐỘ THẤP - Điểm: {risk_score:.2f}] Phản ánh {s_label} chưa có dấu hiệu nguy hiểm tức thời. Hồ sơ đã được lưu trữ vào hệ thống theo dõi định kỳ."
