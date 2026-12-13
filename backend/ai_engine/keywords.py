"""
Dò từ khóa (thành phần K của điểm nguy cơ) và luật nâng mức tối thiểu.

Chạy trong vài mili-giây ngay khi nhận báo cáo, nên dùng được cho cảnh báo tức thì trong lúc Qwen
còn đang phân tích (khoảng 20 giây). Dựa trên bản của nhóm (NCKH...--Nhan, ai_engine/services/keywords.py
và preprocess.py), bổ sung nhóm vũ khí, xâm hại tình dục, bắt nạt khác và tình huống đang xảy ra.

- Mỗi mẫu (regex viết có dấu) thuộc một nhóm và có trọng số nghiêm trọng. Văn bản không dấu được dò
  bằng phiên bản bỏ dấu của mẫu.
- K = trọng số lớn nhất + 0.05 mỗi nhóm hành vi khác (tối đa +0.10)
      + 0.10 nếu bạo lực / đe dọa đi kèm thời gian hoặc địa điểm cụ thể.
- Luật (RULES) chỉ NÂNG mức nguy cơ tối thiểu, không bao giờ hạ, để không bỏ sót ca nguy hiểm
  khi mô hình đánh giá thấp.

Danh sách từ khóa là bản đầu, cần nhóm và chuyên gia rà soát, bổ sung.
"""
import re
import unicodedata
from dataclasses import dataclass, field

from cases.choices import LEVEL_RANK, Level

KEYWORD_VERSION = "kw-v1"

# ------------------------------------------------------------------ chuẩn hóa văn bản
TEENCODE = {
    "k": "không", "ko": "không", "kh": "không", "khg": "không", "hok": "không", "hông": "không",
    "khum": "không", "m": "mày", "mi": "mày", "t": "tao", "tau": "tao",
    "dc": "được", "đc": "được", "j": "gì", "z": "vậy", "v": "vậy",
    "ng": "người", "ns": "nói", "nt": "nhắn tin", "ib": "nhắn tin", "trc": "trước", "r": "rồi",
    "bik": "biết", "bít": "biết", "cx": "cũng", "vs": "với", "ms": "mới", "dt": "điện thoại", "đt": "điện thoại",
    "hs": "học sinh", "gv": "giáo viên", "đm": "địt mẹ", "dm": "địt mẹ", "đcm": "địt con mẹ", "dcm": "địt con mẹ",
}
LEET = str.maketrans({"0": "o", "1": "i", "3": "e", "4": "a", "@": "a", "$": "s"})
_REPEAT = re.compile(r"([^\W\d_])\1{2,}")      # "ngooooo" -> "ngo"
_QUOTES = re.compile(r"[\"'“”‘’`«»]")          # 'xử' em -> xử em
_TOKEN = re.compile(r"\w+|[^\w\s]", re.UNICODE)
_SPACES = re.compile(r"\s+")
_VN_MARKS = set("ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ")


def strip_accents(text: str) -> str:
    text = text.replace("đ", "d").replace("Đ", "D")
    return "".join(c for c in unicodedata.normalize("NFD", text) if unicodedata.category(c) != "Mn")


def has_diacritics(text: str) -> bool:
    return any(c in _VN_MARKS for c in text.lower())


def _fix_leet(token: str) -> str:
    # Chỉ đổi số -> chữ khi token lẫn cả chữ và số (giữ nguyên "15h", "2025")
    if any(c.isalpha() for c in token) and any(c in "0134@$" for c in token) and not re.fullmatch(r"\d+[hgpm]?", token):
        return token.translate(LEET)
    return token


def normalize(text: str) -> str:
    if not text:
        return ""
    text = _REPEAT.sub(r"\1", _QUOTES.sub(" ", unicodedata.normalize("NFC", text).lower()))
    tokens = [TEENCODE.get(t, t) for t in (_fix_leet(t) for t in _TOKEN.findall(text))]
    return _SPACES.sub(" ", " ".join(tokens)).strip()


# ------------------------------------------------------------------ từ điển
_TARGET = r"(?:mày|nó|tao|em|bạn|mi|cậu|chúng mày|thằng \w+|con \w+)"
_WEAPON = r"(?:dao|dao rọc giấy|kéo|compa|gậy|gậy sắt|côn|mã tấu|súng|vỏ chai|chai vỡ|gạch|thanh sắt|dùi cui)"

LEXICON = {
    "self_harm": [
        (r"tự tử", 1.0), (r"tự sát", 1.0), (r"muốn chết", 0.95), (r"không muốn sống", 0.95),
        (r"rạch tay", 0.95), (r"nhảy lầu", 0.95), (r"nhảy cầu", 0.9), (r"uống thuốc ngủ", 0.9),
        (r"kết thúc cuộc đời", 0.95), (r"chết đi cho xong", 0.95), (r"tự làm hại", 0.9),
        (r"sống không nổi", 0.85), (r"không còn lý do để sống", 0.95), (r"biến mất (?:luôn|mãi mãi|khỏi)", 0.8),
    ],
    "weapon": [
        (rf"(?:cầm|mang|rút|cầm theo|dí|vung|giấu) (?:theo )?(?:một |cái |con )?{_WEAPON}", 0.95),
        (rf"(?:đâm|chém|rạch|đánh) (?:\w+ )?bằng {_WEAPON}", 0.95), (r"có vũ khí", 0.9),
    ],
    "emergency": [  # đang xảy ra, cần cứu ngay
        (r"đang bị (?:đánh|đánh hội đồng|đâm|chém|đuổi đánh|vây|nhốt|giữ|bắt nhốt|sàm sỡ|sờ soạng)", 0.95),
        (r"(?:cứu em|cứu tôi|cứu với|cứu mình)", 0.9), (r"đang chảy máu", 0.9), (r"bất tỉnh", 0.9),
        (r"(?:đang|vẫn) (?:đứng|chờ) (?:ngoài|ở) cửa", 0.6),
    ],
    "violence": [
        (rf"đánh {_TARGET}", 0.85), (r"bị đánh", 0.8), (r"đánh hội đồng", 0.9), (r"đánh nhau", 0.7),
        (r"ẩu đả", 0.8), (rf"(?:đập|đấm|đạp|tát|đá) (?:vào )?{_TARGET}", 0.85), (r"bị (?:đập|đấm|đạp|tát|đá)", 0.8),
        (rf"(?:đâm|chém) (?:chết )?{_TARGET}", 0.95), (rf"giết {_TARGET}", 1.0), (r"giết chết", 1.0),
        (r"xô ngã", 0.7), (r"túm tóc", 0.7), (r"giật tóc", 0.7), (r"bóp cổ", 0.9), (r"gãy tay", 0.85),
        (r"bị thương", 0.8), (r"bầm tím", 0.7), (r"bị bầm", 0.65),
        (r"(?:tát|đấm|đá|đánh|đạp) vào (?:mặt|bụng|đầu|gáy|chân|lưng|người)", 0.8), (r"đẩy (?:\w+ )?ngã", 0.7),
    ],
    "threat": [
        (r"coi chừng", 0.7), (r"liệu hồn", 0.75), (rf"xử {_TARGET}", 0.85), (r"cho \w+ biết tay", 0.75),
        (r"biết tay", 0.7), (r"đợi đấy", 0.6), (r"chờ đấy", 0.6), (r"không yên đâu", 0.7), (r"đừng hòng", 0.6),
        (r"không tha", 0.7), (r"trả thù", 0.8), (r"đừng tới lớp", 0.7), (r"đừng đến trường", 0.7),
        (r"cẩn thận cái mạng", 0.9), (r"(?:sẽ|dọa) (?:đánh|giết|xử|rạch)", 0.85), (r"đe dọa", 0.7),
    ],
    "sexual": [
        (r"sờ soạng", 0.9), (r"sàm sỡ", 0.9), (r"chụp lén", 0.7),
        (r"(?:quay|chụp) lén.{0,80}(?:nhà vệ sinh|phòng thay đồ|phòng tắm)", 0.95),
        (r"(?:nhà vệ sinh|phòng thay đồ|phòng tắm).{0,80}(?:quay|chụp) lén", 0.95),
        (r"khiếm nhã", 0.7), (r"chạm vào người", 0.75), (r"kéo dây áo", 0.8), (r"hiếp", 1.0),
        (r"ảnh nóng", 0.9), (r"ảnh nhạy cảm", 0.9), (r"ảnh khỏa thân", 0.9), (r"khỏa thân", 0.8),
        (r"gạ gẫm", 0.85), (r"gạ tình", 0.9), (r"đụng chạm", 0.75), (r"sờ (?:vào )?(?:người|đùi|ngực|mông)", 0.9),
        (r"áp sát", 0.6), (r"đùa tục tĩu", 0.6), (r"quấy rối tình dục", 0.95), (r"xâm hại", 0.9),
    ],
    "privacy": [
        (r"tung ảnh", 0.85), (r"quay lén", 0.7), (r"phát tán", 0.85), (r"tung clip", 0.85), (r"lộ ảnh", 0.85),
        (r"(?:thì|là) tao (?:đăng|tung|gửi) lên", 0.9), (r"(?:có|giữ) ảnh của \w+", 0.7),
        (r"đăng ảnh", 0.5), (r"bóc phốt", 0.6), (r"tài khoản giả", 0.6), (r"giả mạo", 0.6),
    ],
    "extortion": [
        (r"nộp tiền", 0.8), (r"đưa tiền", 0.7), (r"tống tiền", 0.9), (r"trấn lột", 0.9), (r"đòi tiền", 0.8),
        (r"phí bảo kê", 0.85), (r"ép (?:buộc|làm|phải|viết|trả)", 0.7), (r"bắt (?:\w+ )?(?:phải|làm|nộp|trả|đưa)", 0.6),
        (r"chặn đường", 0.75), (r"không nghe lời", 0.6),
    ],
    "exclusion": [
        (rf"(?:đừng|không) (?:ai )?(?:được )?chơi với {_TARGET}", 0.65), (r"tẩy chay", 0.65), (r"cô lập", 0.6),
        (r"(?:đuổi|kick|xóa|loại) (?:\w+ )?khỏi (?:\w+ )?(?:nhóm|group)", 0.6), (r"chặn tài khoản", 0.5), (r"không (?:ai )?(?:chịu )?(?:chơi|nói chuyện) với", 0.6),
        (r"không cho (?:\w+ )?vào nhóm", 0.55), (r"bỏ (?:em|tôi|mình) lại", 0.5), (r"phớt lờ", 0.5),
        (r"ngồi một mình", 0.4), (r"lạc lõng", 0.4),
    ],
    "insult": [
        (r"ngu", 0.45), (r"óc chó", 0.6), (r"đồ (?:khốn|chó|điên|rác|nhà quê)", 0.6), (r"thằng khốn", 0.6),
        (r"con điên", 0.55), (r"mất dạy", 0.5), (r"vô học", 0.5), (r"địt (?:con )?mẹ", 0.6), (r"chửi", 0.5),
        (r"đồ ăn hại", 0.5), (r"thứ rác rưởi", 0.6), (r"câm mồm", 0.5), (r"chế giễu", 0.5), (r"nhại", 0.45),
        (r"lăng mạ", 0.6), (r"miệt thị", 0.55), (r"pê đê", 0.6), (r"bê đê", 0.6), (r"não cá vàng", 0.5),
    ],
    "body_shaming": [
        (r"(?:con|thằng|đồ) (?:heo|lợn|béo|mập)", 0.6), (r"béo như", 0.6), (r"mặt như", 0.5),
        (r"xấu như", 0.55), (r"đen như", 0.55), (r"lùn tịt", 0.5), (r"xấu xí", 0.45), (r"quái vật", 0.5),
    ],
    "other_bullying": [
        (r"giấu (?:cặp|sách|vở|đồ|giày|dép)", 0.6), (r"vứt (?:cặp|sách|vở|đồ) (?:vào|xuống)", 0.6),
        (r"(?:lấy|chiếm|giật) (?:đồ|tiền|cặp|điện thoại)", 0.6), (r"chạy việc vặt", 0.55),
        (r"(?:làm|viết) (?:bài )?hộ", 0.5), (r"bắt (?:\w+ )?quỳ", 0.7), (r"chép phạt", 0.5),
        (r"kiểm tra điện thoại", 0.5), (r"theo dõi vị trí", 0.55),
    ],
    "time_place": [  # không tự tạo điểm, chỉ tăng mức khi đi kèm bạo lực / đe dọa
        (r"sau giờ học", 0.0), (r"tan học", 0.0), (r"giờ ra chơi", 0.0), (r"cổng (?:trường|sau)", 0.0),
        (r"nhà vệ sinh", 0.0), (r"căn tin", 0.0), (r"căng tin", 0.0), (r"nhà xe", 0.0), (r"sân sau", 0.0),
        (r"ngày mai", 0.0), (r"tối nay", 0.0), (r"chiều nay", 0.0), (r"sáng mai", 0.0), (r"chỗ vắng", 0.0),
        (r"\d{1,2}\s?(?:h|giờ)(?:\s?\d{1,2})?", 0.0),
    ],
}

CATEGORY_VI = {
    "self_harm": "tự gây hại", "weapon": "vũ khí", "emergency": "đang xảy ra / cần cứu ngay",
    "violence": "bạo lực thể chất", "threat": "đe dọa", "sexual": "xâm hại / quấy rối tình dục",
    "privacy": "phát tán thông tin, hình ảnh riêng tư", "extortion": "ép buộc / tống tiền",
    "exclusion": "cô lập, tẩy chay", "insult": "xúc phạm", "body_shaming": "miệt thị ngoại hình",
    "other_bullying": "bắt nạt khác", "time_place": "thời gian / địa điểm cụ thể",
}
CONTEXT_CATEGORY = "time_place"
DIRECT_HARM = {"violence", "threat", "weapon"}


def _compile(pattern: str) -> re.Pattern:
    return re.compile(rf"(?<!\w){pattern}(?!\w)", re.UNICODE)


_COMPILED = [(cat, _compile(p), _compile(strip_accents(p)), w) for cat, items in LEXICON.items() for p, w in items]


# ------------------------------------------------------------------ luật nâng mức
@dataclass(frozen=True)
class Rule:
    code: str
    name: str
    min_level: str


RULES = {
    "sos": Rule("sos", "Báo cáo SOS", Level.HIGH),
    "kw_tu_hai": Rule("kw_tu_hai", "Từ khóa tự gây hại", Level.CRITICAL),
    "kw_khan_cap": Rule("kw_khan_cap", "Từ khóa sự việc đang xảy ra (đang bị đánh, cứu em...)", Level.CRITICAL),
    "kw_vu_khi": Rule("kw_vu_khi", "Từ khóa có vũ khí", Level.HIGH),
    "kw_xam_hai": Rule("kw_xam_hai", "Từ khóa xâm hại / quấy rối tình dục", Level.HIGH),
    "kw_phat_tan": Rule("kw_phat_tan", "Từ khóa phát tán hình ảnh, thông tin riêng tư", Level.HIGH),
    "kw_bao_luc": Rule("kw_bao_luc", "Từ khóa bạo lực / đe dọa trực tiếp", Level.HIGH),
    "kw_cu_the": Rule("kw_cu_the", "Lời đe dọa kèm thời gian hoặc địa điểm cụ thể", Level.HIGH),
}
RULE_NAMES = {code: r.name for code, r in RULES.items()}


@dataclass
class KeywordResult:
    score: float                                  # K
    highlights: list = field(default_factory=list)  # [{"phrase", "category", "weight"}], nặng nhất trước
    categories: set = field(default_factory=set)
    rules: list = field(default_factory=list)     # mã luật nâng mức đã khớp (RULES)

    @property
    def min_level(self) -> str | None:
        """Mức tối thiểu theo các luật đã khớp (None nếu không có luật nào)."""
        levels = [RULES[c].min_level for c in self.rules]
        return max(levels, key=lambda lv: LEVEL_RANK[lv]) if levels else None

    def max_weight(self, *cats) -> float:
        return max((h["weight"] for h in self.highlights if h["category"] in cats), default=0.0)


def detect(text: str, report_type: str = "") -> KeywordResult:
    norm = normalize(text)
    accented = has_diacritics(norm)
    haystack = norm if accented else strip_accents(norm)

    highlights, seen = [], set()
    for cat, pat_acc, pat_plain, weight in _COMPILED:
        for m in (pat_acc if accented else pat_plain).finditer(haystack):
            if (cat, m.group(0)) not in seen:
                seen.add((cat, m.group(0)))
                highlights.append({"phrase": m.group(0), "category": cat, "weight": weight})
    highlights.sort(key=lambda h: -h["weight"])
    categories = {h["category"] for h in highlights}

    scored = [h for h in highlights if h["category"] != CONTEXT_CATEGORY]
    score = 0.0
    if scored:
        score = max(h["weight"] for h in scored)
        score += min((len({h["category"] for h in scored}) - 1) * 0.05, 0.10)
        if categories & DIRECT_HARM and CONTEXT_CATEGORY in categories:
            score += 0.10
    result = KeywordResult(round(min(score, 1.0), 4), highlights, categories)

    rules = []
    if (report_type or "").lower() == "sos":
        rules.append("sos")
    if "self_harm" in categories:
        rules.append("kw_tu_hai")
    if result.max_weight("emergency") >= 0.9:
        rules.append("kw_khan_cap")
    if result.max_weight("weapon") >= 0.9:
        rules.append("kw_vu_khi")
    if result.max_weight("sexual") >= 0.85:
        rules.append("kw_xam_hai")
    if result.max_weight("privacy") >= 0.85:
        rules.append("kw_phat_tan")
    if result.max_weight("violence", "threat") >= 0.85:
        rules.append("kw_bao_luc")
    # Lời đe dọa có hẹn giờ / chỗ ("tan học ra cổng sau"): nguy cơ sắp xảy ra.
    # Bạo lực đã xảy ra ở một địa điểm thì không tính (địa điểm chỉ là nơi xảy ra).
    if "threat" in categories and CONTEXT_CATEGORY in categories:
        rules.append("kw_cu_the")
    result.rules = rules
    return result
