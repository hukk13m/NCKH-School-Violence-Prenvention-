# SVPS Model Pack

Gồm: `severity_model.pkl` (model đã train, bundle `svps-severity-v1`), `risk_engine.py` (lõi tính RiskScore), `api_server.py` (API HTTP cho giao diện).

## Cài đặt
    python3 -m venv venv && source venv/bin/activate
    pip install -r requirements.txt

Nếu `scikit-learn==1.8.0` không cài được trên phiên bản Python của bạn, train lại pickle trong chính môi trường đó bằng `train_severity_model.py` (đừng dùng pickle khác phiên bản).

## Dùng trực tiếp trong Python
    from risk_engine import RiskEngine
    engine = RiskEngine("severity_model.pkl")
    print(engine.analyze("Có bạn bị chặn đường và đánh sau giờ học hôm qua."))

## Dùng qua API (Flutter / React / bất kỳ giao diện nào)
    uvicorn api_server:app --host 0.0.0.0 --port 9000
    POST http://<IP máy chạy>:9000/analyze   {"text": "...", "frequency_count": 1, "history_count": 0}

Lần đầu chạy sẽ tải PhoBERT từ Hugging Face (cần mạng). Điểm kỳ vọng với F=1, H=0: 0.171 / 0.619 / 0.654 / 0.640 cho 4 câu mẫu trong Prototype.py.

Lưu ý: chỉ load file .pkl từ nguồn tin cậy. CORS đang mở cho demo, chưa có xác thực.
