"""
Danh sách lựa chọn chuẩn của SVPS. DB và API chỉ lưu/trao đổi MÃ (cột 1); tên Việt/Anh chỉ để hiển thị.
Mã loại vụ việc trùng với mã nhãn của bộ dự đoán (svps_model_pack/svps_config.json) để so được
nhãn người chọn với nhãn AI. Đổi danh sách ở đây thì phải đổi cả config AI và front-end
(front-end/lib/core/constants/choice_labels.dart).
"""
from django.db import models


class IncidentType(models.TextChoices):
    KHONG_VI_PHAM = "khong_vi_pham", "Không vi phạm"
    XUC_PHAM = "xuc_pham", "Xúc phạm, lăng mạ"
    CO_LAP = "co_lap", "Cô lập, tẩy chay"
    DE_DOA = "de_doa", "Đe dọa, ép buộc"
    BAO_LUC_THE_CHAT = "bao_luc_the_chat", "Bạo lực thể chất"
    XAM_HAI_TINH_DUC = "xam_hai_tinh_duc", "Quấy rối, xâm hại tình dục"
    VI_PHAM_KHAC = "vi_pham_khac", "Vi phạm nội quy khác"


class Level(models.TextChoices):
    """Dùng chung cho mức ưu tiên của vụ việc và mức nguy cơ AI."""
    LOW = "low", "Thấp"
    MEDIUM = "medium", "Trung bình"
    HIGH = "high", "Cao"
    CRITICAL = "critical", "Khẩn cấp"


LEVEL_RANK = {Level.LOW: 0, Level.MEDIUM: 1, Level.HIGH: 2, Level.CRITICAL: 3}


class CaseStatus(models.TextChoices):
    NEW = "new", "Mới tiếp nhận"
    IN_PROGRESS = "in_progress", "Đang thụ lý"
    ESCALATED = "escalated", "Chuyển cấp khẩn cấp"
    RESOLVED = "resolved", "Đã giải quyết"
    CLOSED = "closed", "Đã đóng hồ sơ"


class ReportType(models.TextChoices):
    REPORT = "report", "Phản ánh"
    SOS = "sos", "SOS khẩn cấp"
    STAFF_REPORT = "staff_report", "Cán bộ / giáo viên báo cáo"


class AssignmentStatus(models.TextChoices):
    PENDING = "pending", "Chờ nhận"
    IN_PROGRESS = "in_progress", "Đang xử lý"
    COMPLETED = "completed", "Hoàn tất"


# ---------------------------------------------------------------- quy đổi giá trị cũ
# Dùng cho migration dữ liệu và để API vẫn nhận các giá trị cũ (Việt/Anh) trong giai đoạn chuyển tiếp.
# None = chưa phân loại (SOS, khủng hoảng tâm lý, "để AI nhận diện" không phải loại hành vi vi phạm).
LEGACY_INCIDENT = {
    "phá hoại tài sản công và cơ sở vật chất": "vi_pham_khac",
    "property damage & vandalism": "vi_pham_khac",
    "gian lận thi cử và vi phạm học thuật": "vi_pham_khac",
    "exam cheating & academic violation": "vi_pham_khac",
    "mất an ninh trật tự và gây rối khuôn viên": "vi_pham_khac",
    "vi phạm quy chế": "vi_pham_khac",
    "vi phạm nề nếp và quy định chung": "vi_pham_khac",
    "discipline & general violation": "vi_pham_khac",
    "trộm cắp và chiếm đoạt tài sản": "vi_pham_khac",
    "theft & asset appropriation": "vi_pham_khac",
    "bắt nạt trên mạng và xúc phạm danh dự": "xuc_pham",
    "bắt nạt trực tuyến (cyberbullying)": "xuc_pham",
    "bắt nạt qua mạng": "xuc_pham",
    "cyberbullying": "xuc_pham",
    "bạo lực học đường và đe dọa thể chất": "bao_luc_the_chat",
    "bạo lực học đường": "bao_luc_the_chat",
    "school violence": "bao_luc_the_chat",
    "đánh nhau và gây rối trật tự": "bao_luc_the_chat",
    "fighting & disorder": "bao_luc_the_chat",
    "quấy rối học đường và đe dọa trấn lột": "de_doa",
    "tống tiền / cưỡng đoạt": "de_doa",
    "tống tiền / cưỡng đoạt tài sản": "de_doa",
    "đe dọa và bắt nạt": "de_doa",
    "tín hiệu cầu cứu khẩn cấp (sos)": None,
    "khẩn cấp / sos": None,
    "trầm cảm, khủng hoảng tâm lý cần hỗ trợ": None,
    "tự động nhận diện (ai phân tích)": None,
    "automatic identification (ai analysis)": None,
}
LEGACY_LEVEL = {"critical": "critical", "khẩn cấp": "critical", "high": "high", "cao": "high",
                "nguy cơ cao": "high", "medium": "medium", "normal": "medium", "trung bình": "medium",
                "bình thường": "medium", "low": "low", "thấp": "low"}
LEGACY_STATUS = {"new": "new", "in progress": "in_progress", "escalated": "escalated",
                 "resolved": "resolved", "closed": "closed"}
LEGACY_REPORT_TYPE = {"sos": "sos", "báo cáo giảng viên": "staff_report"}  # còn lại -> report
LEGACY_ASSIGNMENT = {"pending": "pending", "in progress": "in_progress", "completed": "completed"}


def _norm(value):
    return (value or "").strip().lower()


def to_incident(value):
    """Mã loại vụ việc, hoặc None nếu chưa phân loại / để AI nhận diện."""
    v = _norm(value)
    if v in IncidentType.values:
        return v
    return LEGACY_INCIDENT.get(v)


def to_level(value, default=Level.MEDIUM):
    v = _norm(value)
    return v if v in Level.values else LEGACY_LEVEL.get(v, default)


def to_status(value):
    v = _norm(value)
    return v if v in CaseStatus.values else LEGACY_STATUS.get(v)


def to_report_type(value):
    v = _norm(value)
    return v if v in ReportType.values else LEGACY_REPORT_TYPE.get(v, ReportType.REPORT)
