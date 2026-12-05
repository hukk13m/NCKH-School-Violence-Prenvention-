# Kết quả baseline - 20261205-121606

Dữ liệu: `synthetic.csv`, `vihsd.csv` - train=6544 (ViHSD 3000, giới hạn 1000/nhãn), dev=1890, test=2540. Dữ liệu mô phỏng chia theo họ mẫu câu để tránh rò rỉ.

τ = ngưỡng nguy hiểm chọn trên dev để tỷ lệ bỏ sót ca đe dọa/tự hại <= 0.10. FNR = tỷ lệ bỏ sót ca nguy hiểm; FPR = tỷ lệ ca không nguy hiểm bị báo là nguy hiểm.

## Tổng hợp trên test (quyết định có τ)

| Mô hình | τ | Accuracy | Macro-F1 | AUROC | FNR nguy hiểm | FPR nguy hiểm | ECE | AUROC có hại (T) | Train (s) |
|---|---|---|---|---|---|---|---|---|---|
| keyword_rules | 0.05 | 0.403 | 0.265 | 0.599 | 0.809 | 0.024 | 0.474 | 0.600 | 0.0 |
| tfidf_lr | 0.10 | 0.567 | 0.446 | 0.907 | 0.096 | 0.176 | 0.143 | 0.871 | 6.2 |
| tfidf_svm | 0.15 | 0.613 | 0.557 | 0.917 | 0.112 | 0.102 | 0.132 | 0.874 | 3.8 |
| bilstm | 0.05 | 0.576 | 0.520 | 0.889 | 0.298 | 0.055 | 0.081 | 0.846 | 74.3 |

## Theo nguồn dữ liệu (test): argmax → có τ

| Mô hình | Nguồn | Macro-F1 | FNR nguy hiểm | FPR nguy hiểm | Recall đe dọa | Recall tự hại | Recall bình thường |
|---|---|---|---|---|---|---|---|
| keyword_rules | học đường (mô phỏng) | 0.297 → 0.297 | 0.809 → 0.809 | 0.079 → 0.079 | 0.333 → 0.333 | 0.000 → 0.000 | 0.950 → 0.950 |
| keyword_rules | ViHSD | 0.248 → 0.248 | - → - | 0.010 → 0.010 | - | - | 0.987 → 0.987 |
| tfidf_lr | học đường (mô phỏng) | 0.521 → 0.400 | 0.697 → 0.096 | 0.006 → 0.592 | 0.353 → 0.912 | 0.211 → 0.868 | 0.880 → 0.800 |
| tfidf_lr | ViHSD | 0.624 → 0.608 | - → - | 0.003 → 0.070 | - | - | 0.745 → 0.696 |
| tfidf_svm | học đường (mô phỏng) | 0.586 → 0.506 | 0.444 → 0.112 | 0.010 → 0.302 | 0.559 → 0.902 | 0.553 → 0.855 | 0.740 → 0.740 |
| tfidf_svm | ViHSD | 0.651 → 0.640 | - → - | 0.006 → 0.051 | - | - | 0.753 → 0.724 |
| bilstm | học đường (mô phỏng) | 0.364 → 0.468 | 0.860 → 0.298 | 0.075 → 0.188 | 0.108 → 0.696 | 0.079 → 0.368 | 0.720 → 0.700 |
| bilstm | ViHSD | 0.603 → 0.599 | - → - | 0.001 → 0.021 | - | - | 0.719 → 0.700 |

## keyword_rules

Tham số chọn trên dev: `{}`, τ = 0.05

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.387 | 0.982 | 0.555 | 850 |
| Xúc phạm | 0.465 | 0.154 | 0.231 | 520 |
| Miệt thị ngoại hình | 0.000 | 0.000 | 0.000 | 76 |
| Cô lập xã hội | 0.962 | 0.987 | 0.974 | 76 |
| Kỳ thị / thù ghét | 0.000 | 0.000 | 0.000 | 764 |
| Bằng chứng bắt nạt mạng | 0.000 | 0.000 | 0.000 | 76 |
| Đe dọa | 0.391 | 0.333 | 0.360 | 102 |
| Nguy cơ tự gây hại | 0.000 | 0.000 | 0.000 | 76 |

Ma trận nhầm lẫn có τ (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
 835   10    2    0    0    0    3    0
 432   80    2    2    0    0    3    1
  76    0    0    0    0    0    0    0
   1    0    0   75    0    0    0    0
 668   82    2    1    0    0    9    2
  38    0    0    0    0    0   38    0
  34    0    0    0    0   34   34    0
  76    0    0    0    0    0    0    0
```

## tfidf_lr

Tham số chọn trên dev: `{"C": 0.5, "dev_macro_f1": 0.6049}`, τ = 0.10

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.707 | 0.708 | 0.708 | 850 |
| Xúc phạm | 0.495 | 0.448 | 0.470 | 520 |
| Miệt thị ngoại hình | 0.143 | 0.013 | 0.024 | 76 |
| Cô lập xã hội | 0.750 | 0.197 | 0.312 | 76 |
| Kỳ thị / thù ghét | 0.681 | 0.520 | 0.589 | 764 |
| Bằng chứng bắt nạt mạng | 1.000 | 0.421 | 0.593 | 76 |
| Đe dọa | 0.246 | 0.912 | 0.388 | 102 |
| Nguy cơ tự gây hại | 0.333 | 0.868 | 0.482 | 76 |

Ma trận nhầm lẫn có τ (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
 602   81    0    4   84    0   44   35
 103  233    1    0   98    0   67   18
  14    0    1    0    4    0   32   25
   0   11    0   15    0    0   22   28
 122  139    5    1  397    0   76   24
   0    0    0    0    0   32   44    0
   1    6    0    0    0    0   93    2
   9    1    0    0    0    0    0   66
```

## tfidf_svm

Tham số chọn trên dev: `{"C": 0.5, "dev_macro_f1": 0.6652}`, τ = 0.15

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.722 | 0.726 | 0.724 | 850 |
| Xúc phạm | 0.524 | 0.490 | 0.506 | 520 |
| Miệt thị ngoại hình | 0.237 | 0.303 | 0.266 | 76 |
| Cô lập xã hội | 0.679 | 0.500 | 0.576 | 76 |
| Kỳ thị / thù ghét | 0.703 | 0.560 | 0.623 | 764 |
| Bằng chứng bắt nạt mạng | 1.000 | 0.500 | 0.667 | 76 |
| Đe dọa | 0.382 | 0.902 | 0.536 | 102 |
| Nguy cơ tự gây hại | 0.411 | 0.855 | 0.556 | 76 |

Ma trận nhầm lẫn có τ (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
 617   75   14   10   86    0   19   29
  87  255   29    2   95    0   29   23
  31    0   23    5    0    0   13    4
   0   20    0   38    0    0    1   17
 108  128   31    1  428    0   49   19
   0    0    0    0    0   38   38    0
   0    9    0    0    0    0   92    1
  11    0    0    0    0    0    0   65
```

## bilstm

Tham số chọn trên dev: `{"best_epoch": 2, "dev_macro_f1": 0.6088, "device": "mps"}`, τ = 0.05

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.655 | 0.700 | 0.677 | 850 |
| Xúc phạm | 0.401 | 0.450 | 0.424 | 520 |
| Miệt thị ngoại hình | 0.525 | 0.421 | 0.467 | 76 |
| Cô lập xã hội | 0.725 | 0.382 | 0.500 | 76 |
| Kỳ thị / thù ghét | 0.680 | 0.575 | 0.623 | 764 |
| Bằng chứng bắt nạt mạng | 0.745 | 0.461 | 0.569 | 76 |
| Đe dọa | 0.357 | 0.696 | 0.472 | 102 |
| Nguy cơ tự gây hại | 0.509 | 0.368 | 0.427 | 76 |

Ma trận nhầm lẫn có τ (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
 595  125   11    8   85    1   15   10
 123  234    2    3  114    0   35    9
  36    0   32    0    3    0    0    5
   1   29    0   29    3    8    6    0
 130  167   15    0  439    0   12    1
   2    1    0    0    2   35   35    1
   5   21    1    0    0    3   71    1
  16    7    0    0    0    0   25   28
```
