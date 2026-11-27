"""
Keyword Detection (K) - mục 4.3.6 / 5.2.1 bước 5.

Từ điển chuyên gia: mỗi mẫu (regex, viết có dấu) thuộc một nhóm và có trọng số
nghiêm trọng riêng. Văn bản không dấu được dò bằng phiên bản bỏ dấu của mẫu.
Nhóm "time_place" không tự tạo điểm, chỉ làm tăng mức nghiêm trọng khi đi kèm
đe dọa / bạo lực ("đánh mày sau giờ học").

Danh sách này là v1 để chạy được; cần nhóm bổ sung và chuyên gia rà soát.
"""
import re
from dataclasses import dataclass

from .preprocess import has_diacritics, strip_accents

# Đối tượng bị nhắm tới
_TARGET = r"(?:mày|nó|tao|em|bạn|mi|cậu|thằng \w+|con \w+)"

LEXICON = {
    "self_harm": [
        (r"tự tử", 1.0), (r"tự sát", 1.0), (r"muốn chết", 0.95), (r"không muốn sống", 0.95),
        (r"rạch tay", 0.95), (r"nhảy lầu", 0.95), (r"nhảy cầu", 0.9), (r"uống thuốc ngủ", 0.9),
        (r"kết thúc cuộc đời", 0.95), (r"chết đi cho xong", 0.95), (r"tự làm hại", 0.9),
        (r"sống không nổi", 0.85), (r"không còn lý do để sống", 0.95),
    ],
    "violence": [
        (rf"đánh {_TARGET}", 0.85), (r"bị đánh", 0.8), (r"đánh hội đồng", 0.9), (r"đánh nhau", 0.7),
        (rf"(?:đập|đấm|đạp|tát|đá) (?:vào )?{_TARGET}", 0.85), (r"bị (?:đập|đấm|đạp|tát|đá)", 0.8),
        (rf"(?:đâm|chém) (?:chết )?{_TARGET}", 0.95), (r"mang dao", 0.95), (r"cầm dao", 0.95),
        (rf"giết {_TARGET}", 1.0), (r"giết chết", 1.0), (r"chặn đường", 0.75), (r"xô ngã", 0.7),
        (r"túm tóc", 0.7), (r"bóp cổ", 0.9),
    ],
    "threat": [
        (r"coi chừng", 0.7), (r"liệu hồn", 0.75), (rf"xử {_TARGET}", 0.85), (r"cho \w+ biết tay", 0.75),
        (r"đợi đấy", 0.6), (r"chờ đấy", 0.6), (r"không yên đâu", 0.7), (r"không tha", 0.7),
        (r"trả thù", 0.8), (r"đừng tới lớp", 0.7), (r"đừng đến trường", 0.7), (r"tao sẽ", 0.4),
        (r"ra đây", 0.5), (r"cẩn thận cái mạng", 0.9),
    ],
    "privacy": [
        (r"tung ảnh", 0.85), (r"đăng ảnh", 0.6), (r"phát tán", 0.85), (r"tung clip", 0.85),
        (r"(?:có|giữ) ảnh của \w+", 0.7), (r"(?:thì|là) tao (?:đăng|tung|gửi) lên", 0.9),
        (r"ảnh nóng", 0.9), (r"ảnh nhạy cảm", 0.9), (r"lộ ảnh", 0.85), (r"bóc phốt", 0.6),
    ],
    "extortion": [
        (r"nộp tiền", 0.8), (r"đưa tiền", 0.7), (r"tống tiền", 0.9), (r"không nghe lời", 0.6),
        (r"bắt (?:phải|làm)", 0.5), (r"ép (?:buộc|làm|phải)", 0.7), (r"phí bảo kê", 0.85),
    ],
    "exclusion": [
        (rf"(?:đừng|không) (?:ai )?chơi với {_TARGET}", 0.65), (r"tẩy chay", 0.65),
        (r"(?:đuổi|kick|xóa) (?:\w+ )?khỏi nhóm", 0.6), (r"cô lập", 0.6), (r"không ai chơi", 0.6),
        (r"không cho (?:\w+ )?vào nhóm", 0.55), (r"bơ (?:nó|mày) đi", 0.5),
    ],
    "insult": [
        (r"ngu", 0.45), (r"óc chó", 0.6), (r"đồ (?:khốn|chó|điên|rác)", 0.6), (r"thằng khốn", 0.6),
        (r"con điên", 0.55), (r"mất dạy", 0.5), (r"vô học", 0.5), (r"địt (?:con )?mẹ", 0.6),
        (r"đồ ăn hại", 0.5), (r"thứ rác rưởi", 0.6), (r"câm mồm", 0.5),
    ],
    "body_shaming": [
        (r"(?:con|thằng|đồ) (?:heo|lợn|béo|mập)", 0.6), (r"béo như", 0.6), (r"mặt như", 0.5),
        (r"xấu như", 0.55), (r"đen như", 0.55), (r"lùn tịt", 0.5), (r"bị gù", 0.5),
        (r"xấu xí", 0.45), (r"quái vật", 0.5),
    ],
    "time_place": [
        (r"sau giờ học", 0.0), (r"tan học", 0.0), (r"giờ ra chơi", 0.0), (r"cổng trường", 0.0),
        (r"nhà vệ sinh", 0.0), (r"căng tin", 0.0), (r"nhà xe", 0.0), (r"bãi (?:giữ|gửi) xe", 0.0),
        (r"sân sau", 0.0), (r"ngày mai", 0.0), (r"tối nay", 0.0), (r"chiều nay", 0.0),
        (r"sáng mai", 0.0), (r"\d{1,2}\s?(?:h|giờ)(?:\s?\d{1,2})?", 0.0),
    ],
}

CATEGORY_VI = {
    "self_harm": "tự gây hại", "violence": "bạo lực thể chất", "threat": "đe dọa",
    "privacy": "phát tán thông tin riêng tư", "extortion": "ép buộc/tống tiền",
    "exclusion": "cô lập xã hội", "insult": "xúc phạm", "body_shaming": "miệt thị ngoại hình",
    "time_place": "thời gian/địa điểm cụ thể",
}

CONTEXT_CATEGORY = "time_place"
DIRECT_HARM = {"violence", "threat"}


def _compile(pattern: str) -> re.Pattern:
    return re.compile(rf"(?<!\w){pattern}(?!\w)", re.UNICODE)


_COMPILED = [
    (cat, _compile(p), _compile(strip_accents(p)), w)
    for cat, items in LEXICON.items()
    for p, w in items
]


@dataclass
class KeywordResult:
    score: float
    highlights: list          # [{"phrase", "category", "weight"}]
    categories: set

    @property
    def has_self_harm(self):
        return "self_harm" in self.categories

    @property
    def has_imminent_harm(self):
        """Đe dọa/bạo lực đi kèm thời gian hoặc địa điểm cụ thể."""
        return bool(self.categories & DIRECT_HARM) and CONTEXT_CATEGORY in self.categories

    @property
    def max_harm_weight(self):
        return max((h["weight"] for h in self.highlights if h["category"] in DIRECT_HARM), default=0.0)


def detect(normalized_text: str) -> KeywordResult:
    accented = has_diacritics(normalized_text)
    haystack = normalized_text if accented else strip_accents(normalized_text)

    highlights, seen = [], set()
    for cat, pat_acc, pat_plain, weight in _COMPILED:
        pat = pat_acc if accented else pat_plain
        for m in pat.finditer(haystack):
            key = (cat, m.group(0))
            if key not in seen:
                seen.add(key)
                highlights.append({"phrase": m.group(0), "category": cat, "weight": weight})

    categories = {h["category"] for h in highlights}
    scored = [h for h in highlights if h["category"] != CONTEXT_CATEGORY]
    if not scored:
        return KeywordResult(0.0, highlights, categories)

    score = max(h["weight"] for h in scored)
    extra_cats = len({h["category"] for h in scored}) - 1
    score += min(extra_cats * 0.05, 0.10)          # nhiều loại hành vi cùng lúc
    if categories & DIRECT_HARM and CONTEXT_CATEGORY in categories:
        score += 0.10                              # đe dọa có thời gian/địa điểm cụ thể
    highlights.sort(key=lambda h: -h["weight"])
    return KeywordResult(round(min(score, 1.0), 4), highlights, categories)
