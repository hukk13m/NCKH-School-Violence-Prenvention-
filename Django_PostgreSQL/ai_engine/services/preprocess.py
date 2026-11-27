"""
Bước 1-2 của pipeline (mục 5.2.1): chuẩn hóa Unicode, teencode, ký tự lặp,
che thông tin định danh trước khi đưa vào mô hình.
"""
import re
import unicodedata

# Teencode / viết tắt phổ biến -> dạng chuẩn. Chỉ map token đứng riêng.
TEENCODE = {
    "k": "không", "ko": "không", "kh": "không", "khg": "không", "hok": "không",
    "hông": "không", "hem": "không", "kô": "không", "khum": "không",
    "m": "mày", "mi": "mày", "t": "tao", "tau": "tao",
    "dc": "được", "đc": "được", "dk": "được", "đk": "được",
    "j": "gì", "ji": "gì", "z": "vậy", "v": "vậy", "zậy": "vậy",
    "bn": "bao nhiêu", "ng": "người", "nguoi": "người",
    "ns": "nói", "nt": "nhắn tin", "ib": "nhắn tin",
    "trc": "trước", "r": "rồi", "ròi": "rồi",
    "bik": "biết", "bít": "biết", "bt": "biết",
    "cx": "cũng", "cg": "cũng", "vs": "với", "ms": "mới",
    "tr": "trời", "ck": "chồng", "vk": "vợ",
    "dt": "điện thoại", "đt": "điện thoại",
    "sn": "sinh nhật", "hs": "học sinh", "gv": "giáo viên",
    "đm": "địt mẹ", "dm": "địt mẹ", "đcm": "địt con mẹ", "dcm": "địt con mẹ",
    "vl": "vãi lồn", "vcl": "vãi cả lồn", "cc": "con cặc", "clgt": "cái lồn gì thế",
}

# Ký tự cố tình thay đổi để né kiểm duyệt: d4nh -> danh, ch3t -> chet
LEET = str.maketrans({"0": "o", "1": "i", "3": "e", "4": "a", "@": "a", "$": "s"})

_URL = re.compile(r"https?://\S+|www\.\S+")
_EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")
_PHONE = re.compile(r"(?<!\d)(?:\+?84|0)(?:[\s.-]?\d){8,10}(?!\d)")
_REPEAT = re.compile(r"([^\W\d_])\1{2,}")  # "ngooooo" -> "ngo" (không đụng chữ số)
_TOKEN = re.compile(r"\w+|[^\w\s]", re.UNICODE)
_SPACES = re.compile(r"\s+")

_VN_DIACRITIC_CHARS = set("ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ")


def mask_pii(text: str) -> str:
    """Che email / số điện thoại / link trước khi phân tích hoặc gửi ra ngoài."""
    text = _URL.sub(" __url__ ", text)
    text = _EMAIL.sub(" __email__ ", text)
    text = _PHONE.sub(" __phone__ ", text)
    return text


def strip_accents(text: str) -> str:
    text = text.replace("đ", "d").replace("Đ", "D")
    return "".join(c for c in unicodedata.normalize("NFD", text) if unicodedata.category(c) != "Mn")


def has_diacritics(text: str) -> bool:
    return any(c in _VN_DIACRITIC_CHARS for c in text.lower())


def _fix_leet(token: str) -> str:
    # Chỉ đổi số -> chữ khi token lẫn cả chữ và số (giữ nguyên "15h", "2025" ...)
    if any(c.isalpha() for c in token) and any(c in "0134@$" for c in token):
        if not re.fullmatch(r"\d+[hgpm]?", token):
            return token.translate(LEET)
    return token


def normalize(text: str) -> str:
    """Văn bản chuẩn hóa dùng cho cả mô hình lẫn dò từ khóa."""
    if not text:
        return ""
    text = unicodedata.normalize("NFC", text).lower()
    text = mask_pii(text)
    text = _REPEAT.sub(r"\1", text)
    tokens = [_fix_leet(tok) for tok in _TOKEN.findall(text)]
    tokens = [TEENCODE.get(tok, tok) for tok in tokens]
    return _SPACES.sub(" ", " ".join(tokens)).strip()
