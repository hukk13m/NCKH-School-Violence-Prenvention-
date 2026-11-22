"""
API nhỏ để mọi giao diện (Flutter, React, Postman...) gọi model qua HTTP.

Chạy:   uvicorn api_server:app --host 0.0.0.0 --port 9000
Thử:    curl -X POST http://localhost:9000/analyze -H "Content-Type: application/json" \
             -d '{"text": "Nó nói sẽ giết bạn học sau khi tan trường."}'
Docs:   http://localhost:9000/docs
"""
import os

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from risk_engine import RiskEngine

app = FastAPI(title="SVPS Risk API")
# Demo: cho mọi nguồn gọi. Bản thật phải giới hạn origin và thêm xác thực.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

DEFAULT_MODEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "severity_model.pkl")
engine = RiskEngine(os.environ.get("SVPS_MODEL", DEFAULT_MODEL))


class AnalyzeRequest(BaseModel):
    text: str
    frequency_count: int = Field(1, ge=1)
    history_count: int = Field(0, ge=0)


@app.get("/health")
def health():
    return {"status": "ok", "model_version": engine.model_version}


@app.post("/analyze")
def analyze(req: AnalyzeRequest):
    return engine.analyze(req.text, req.frequency_count, req.history_count)
