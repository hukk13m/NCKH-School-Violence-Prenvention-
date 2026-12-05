# ai_research - dữ liệu, huấn luyện và đánh giá mô hình

Tách khỏi Django: các script chỉ import `ai_engine/services/` (preprocess, keywords, labels)
nên văn bản lúc train và lúc chạy thật được xử lý giống hệt nhau.

## Quy trình

```bash
cd Django_PostgreSQL
venv/bin/python ai_research/download_vihsd.py                # 0. (một lần) tải ViHSD, cần token HF
venv/bin/python ai_research/build_dataset.py                 # 1. tạo data/processed/synthetic.csv (+ vihsd.csv)
venv/bin/python ai_research/train_baselines.py --export      # 2. train + chọn τ + đánh giá + xuất model
venv/bin/python -m unittest discover ai_research/tests       # kiểm tra script
```

`--export` ghi `ml_models/severity_model_v2.pkl` (mô hình sklearn có macro-F1 trên **dev** cao
nhất, kèm ngưỡng nguy hiểm τ). Engine đọc file này qua `settings.AI_SEVERITY_MODEL`; nếu thiếu
thì quay về model v1.

## Ngưỡng nguy hiểm τ

Bỏ sót ca đe dọa/tự hại nguy hiểm hơn báo nhầm, nên ngoài argmax còn có quyết định có tính chi phí:
nếu `P(đe dọa) + P(tự hại) >= τ` thì coi là nguy hiểm. τ là giá trị lớn nhất trên dev giữ tỷ lệ bỏ
sót <= `--target-fnr` (mặc định 0.10). Trong engine, cờ này chỉ bảo đảm vụ việc **không bị xếp mức
Thấp** (tối thiểu Trung bình, có giáo viên xem) vì tỷ lệ báo nhầm còn cao; mức Cao/Khẩn cấp vẫn
do điểm RiskScore và luật từ khóa quyết định.

## Nhãn (mục 5.2.2)

Định nghĩa trong `ai_engine/services/labels.py`: normal, insult, body_shaming,
social_exclusion, hate_speech, cyberbullying, threat, self_harm. Mỗi nhãn có trọng số
nghiêm trọng; `T = Σ P(nhãn) × severity(nhãn)`.

## Dữ liệu

| Nguồn | Trạng thái |
|---|---|
| Mô phỏng (`synthetic_templates.py`) | ~600 câu/nhãn sinh từ 16-24 họ mẫu câu/nhãn, có nhiễu teencode, bỏ dấu, emoji |
| ViHSD (`uitnlp/vihsd`) | Đã dùng: CLEAN→normal, OFFENSIVE→insult, HATE→hate_speech, giữ split gốc. Cần token HF (`download_vihsd.py`). **Không commit** (`data/raw/`, `data/processed/vihsd.csv` đã gitignore) |
| Khảo sát / phản ánh thật đã ẩn danh | Chưa có |

Chia train/dev/test **theo họ mẫu câu**: câu trong test được sinh từ khung câu mà mô hình
chưa thấy khi train. Nếu chia ngẫu nhiên, điểm số sẽ cao giả tạo.

Mặc định train chỉ lấy tối đa **1000 câu ViHSD mỗi nhãn** (`--vihsd-train-cap`): lấy nhiều hơn làm
mô hình nghiêng về 3 nhãn của ViHSD và bỏ sót ca tự hại nhiều hơn.

**Việc nhóm cần làm:** đọc lại `data/processed/synthetic.csv`, sửa nhãn sai, thêm mẫu câu mới
vào `synthetic_templates.py` (nhất là nhóm normal và hate_speech) và bổ sung câu thật đã ẩn danh.

## Kết quả hiện tại

Xem `results/<lần chạy>/report.md` (có bảng tách theo nguồn dữ liệu).

**Mô hình đang dùng: TF-IDF + SVM, ViHSD 1000/nhãn, τ = 0.15** (`results/20261205-121606`).
Trên phần học đường của tập test (khung câu chưa thấy khi train):

| Quyết định | Macro-F1 | Bỏ sót ca nguy hiểm (FNR) | Báo nhầm nguy hiểm (FPR) | Recall đe dọa | Recall tự hại | Recall bình thường |
|---|---|---|---|---|---|---|
| argmax | 0.59 | 0.44 | 0.01 | 0.56 | 0.55 | 0.74 |
| có τ | 0.51 | **0.11** | 0.30 | 0.90 | 0.86 | 0.74 |

Trên ViHSD test: Macro-F1 0.65, FPR nguy hiểm khi dùng τ là 0.05.

Quá trình đi đến cấu hình này:

| Lần chạy | Kết quả chính |
|---|---|
| Chỉ mô phỏng (`20261127-160325`) | Macro-F1 0.54 nhưng gần như không nhận ra câu bình thường (recall 0.00-0.11). AUROC có hại/bình thường của T: model v1 cũ 0.51, v2 0.77 |
| + toàn bộ ViHSD (`20261205-114836`) | Nhận đúng câu bình thường (0.80), AUROC của T lên 0.97, nhưng bỏ sót ca nguy hiểm tăng từ 0.29 lên 0.48 (recall tự hại 1.00 → 0.51) |
| Thử giới hạn ViHSD 500 / 1000 / 2000 / không giới hạn, có τ | 1000/nhãn cân bằng nhất: FNR 0.11 với FPR thấp nhất (tổng 0.10). 500 và 2000 cần τ thấp hơn nên FPR 0.22-0.23 |

Hạn chế:
- Muốn bỏ sót dưới khoảng 11% thì khoảng 30% ca có hại khác (xúc phạm, cô lập, bắt nạt mạng)
  cũng bị nghi nguy hiểm, nghĩa là mô hình chưa tách được "đe dọa/tự hại" với các hành vi có hại
  khác khi gặp khung câu mới.
- τ rất thấp (0.15) cho thấy xác suất của mô hình trên câu lạ còn quá thấp so với thực tế. Đây là
  chỗ giai đoạn 3 (LLM + hiệu chỉnh thống kê) cần cải thiện.
- Số họ mẫu câu ít nên kết quả dao động mạnh theo cách chia; dữ liệu mô phỏng không thay thế
  được dữ liệu thật.
