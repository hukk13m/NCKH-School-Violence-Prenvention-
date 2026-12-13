"""
API nhỏ để mọi giao diện (Flutter, React, Postman...) gọi model qua HTTP.

Chạy:   uvicorn api_server:app --host 127.0.0.1 --port 9000
        (chỉ nhận kết nối từ máy này; cần header X-API-Key = SVPS_API_KEY trong .env)
Thử:    curl -X POST http://localhost:9000/analyze -H "Content-Type: application/json" -H "X-API-Key: <khóa>" \
             -d '{"text": "Nó nói sẽ giết bạn học sau khi tan trường."}'
"""
import hmac
import os
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

from risk_engine import RiskEngine

def _load_env(path: Path):
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            if "=" in line and not line.lstrip().startswith("#"):
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip())


_load_env(Path(__file__).with_name(".env"))
API_KEY = os.environ.get("SVPS_API_KEY", "")
if not API_KEY:
    raise RuntimeError("Thiếu SVPS_API_KEY (đặt trong svps_model_pack/.env, giống backend/.env)")


def require_key(x_api_key: str = Header(default="")):
    """Chỉ backend (biết khóa) được gọi model; so sánh thời gian hằng để không dò được khóa."""
    if not hmac.compare_digest(x_api_key.encode(), API_KEY.encode()):
        raise HTTPException(status_code=401, detail="Sai hoặc thiếu X-API-Key")


# Tắt trang /docs công khai; chỉ backend gọi API này nên không cần CORS cho trình duyệt.
app = FastAPI(title="SVPS Risk API", docs_url=None, redoc_url=None, openapi_url=None)

DEFAULT_MODEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "severity_model.pkl")
# SVPS_ENGINE=local (mặc định, model quyết định Qwen chạy cục bộ) | legacy (PhoBERT + .pkl)
engine = RiskEngine(os.environ.get("SVPS_MODEL", DEFAULT_MODEL))
engine.warmup()


class AnalyzeRequest(BaseModel):
    text: str = Field(..., max_length=20000)
    frequency_count: int = Field(1, ge=1)
    history_count: int = Field(0, ge=0)
    # Nội dung đã chuyển thành văn bản từ file đính kèm (ghi âm, OCR ảnh...), tùy chọn
    extra_state: dict[str, str] | None = None
    # K tính bằng từ điển từ khóa ở backend (bỏ trống = K theo loại hành vi AI chọn)
    keyword_score: float | None = Field(None, ge=0, le=1)
    # Mức tối thiểu (low/medium/high/critical) và mã lý do từ luật của backend (SOS, từ khóa)
    min_level: str | None = None
    min_level_reasons: list[str] = Field(default_factory=list, max_length=20)


@app.get("/health")
def health():
    return {"status": "ok", "engine": engine.engine_in_use, "model_version": engine.model_version}


@app.get("/config", dependencies=[Depends(require_key)])
def config():
    """Trọng số, ngưỡng, nhãn hiện hành: giao diện đọc từ đây thay vì gán cứng."""
    return engine.public_config()


@app.post("/analyze", dependencies=[Depends(require_key)])
def analyze(req: AnalyzeRequest):
    return engine.analyze(req.text, req.frequency_count, req.history_count, req.extra_state,
                          req.keyword_score, req.min_level, req.min_level_reasons)
