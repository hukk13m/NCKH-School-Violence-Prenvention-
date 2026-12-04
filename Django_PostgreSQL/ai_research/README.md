# ai_research - dữ liệu, huấn luyện và đánh giá mô hình

Tách khỏi Django: các script chỉ import `ai_engine/services/` (preprocess, keywords, labels)
nên văn bản lúc train và lúc chạy thật được xử lý giống hệt nhau.

## Quy trình

```bash
cd Django_PostgreSQL
venv/bin/python ai_research/build_dataset.py                 # 1. tạo data/processed/dataset.csv
venv/bin/python ai_research/train_baselines.py --export      # 2. train + đánh giá + xuất model
venv/bin/python -m unittest discover ai_research/tests       # kiểm tra script
```

`--export` ghi `ml_models/severity_model_v2.pkl` (mô hình sklearn có macro-F1 trên **dev** cao
nhất). Engine đọc file này qua `settings.AI_SEVERITY_MODEL`; nếu thiếu thì quay về model v1.

## Nhãn (mục 5.2.2)

Định nghĩa trong `ai_engine/services/labels.py`: normal, insult, body_shaming,
social_exclusion, hate_speech, cyberbullying, threat, self_harm. Mỗi nhãn có trọng số
nghiêm trọng; `T = Σ P(nhãn) × severity(nhãn)`.

## Dữ liệu

| Nguồn | Trạng thái |
|---|---|
| Mô phỏng (`synthetic_templates.py`) | ~600 câu/nhãn sinh từ 16-24 họ mẫu câu/nhãn, có nhiễu teencode, bỏ dấu, emoji |
| ViHSD (`uitnlp/vihsd`) | Repo bị khóa: cần đăng nhập HuggingFace và đồng ý điều khoản, xem `download_vihsd.py` |
| Khảo sát / phản ánh thật đã ẩn danh | Chưa có |

Chia train/dev/test **theo họ mẫu câu**: câu trong test được sinh từ khung câu mà mô hình
chưa thấy khi train. Nếu chia ngẫu nhiên, điểm số sẽ cao giả tạo.

**Việc nhóm cần làm:** đọc lại `data/processed/dataset.csv`, sửa nhãn sai, thêm mẫu câu mới
vào `synthetic_templates.py` (nhất là nhóm normal và hate_speech) và bổ sung câu thật đã ẩn danh.

## Kết quả hiện tại

Xem `results/<lần chạy>/report.md`. Lần chạy đầu (chỉ dữ liệu mô phỏng, test là 2-3 họ mẫu
chưa thấy cho mỗi nhãn):

| Mô hình | Macro-F1 | AUROC | FNR nguy hiểm | ECE |
|---|---|---|---|---|
| Luật từ khóa | 0.30 | 0.63 | 0.81 | 0.51 |
| TF-IDF + LR | 0.52 | 0.89 | 0.35 | 0.15 |
| TF-IDF + SVM | 0.54 | 0.93 | 0.29 | 0.13 |
| BiLSTM | 0.41 | 0.82 | 0.51 | 0.18 |

So sánh điểm T trên cùng tập test: model v1 cũ có AUROC có hại/bình thường **0.51** (gần như
ngẫu nhiên), model v2 (TF-IDF + LR) đạt **0.77**.

Hạn chế: số họ mẫu câu ít nên kết quả dao động mạnh theo cách chia; dữ liệu mô phỏng không
thay thế được dữ liệu thật. Đây là mốc so sánh cho giai đoạn 3 (LLM + hiệu chỉnh thống kê).
