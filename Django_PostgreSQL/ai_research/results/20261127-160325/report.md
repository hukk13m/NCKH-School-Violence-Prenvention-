# Kết quả baseline - 20261127-160325

Dữ liệu: `dataset.csv` - train=3544, dev=658, test=658. Chia theo họ mẫu câu (template) để tránh rò rỉ.

| Mô hình | Accuracy | Macro-F1 | AUROC | AUPRC | FNR nguy hiểm | ECE | AUROC có hại (T) | Train (s) |
|---|---|---|---|---|---|---|---|---|
| keyword_rules | 0.368 | 0.297 | 0.627 | 0.303 | 0.809 | 0.509 | 0.679 | 0.0 |
| tfidf_lr | 0.529 | 0.515 | 0.888 | 0.628 | 0.348 | 0.149 | 0.771 | 1.8 |
| tfidf_svm | 0.570 | 0.544 | 0.926 | 0.673 | 0.292 | 0.130 | 0.664 | 2.2 |
| bilstm | 0.422 | 0.412 | 0.824 | 0.576 | 0.506 | 0.175 | 0.639 | 44.3 |

## keyword_rules

Tham số chọn trên dev: `{}`

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.219 | 0.950 | 0.356 | 100 |
| Xúc phạm | 0.884 | 0.500 | 0.639 | 76 |
| Miệt thị ngoại hình | 0.000 | 0.000 | 0.000 | 76 |
| Cô lập xã hội | 1.000 | 0.987 | 0.993 | 76 |
| Kỳ thị / thù ghét | 0.000 | 0.000 | 0.000 | 76 |
| Bằng chứng bắt nạt mạng | 0.000 | 0.000 | 0.000 | 76 |
| Đe dọa | 0.472 | 0.333 | 0.391 | 102 |
| Nguy cơ tự gây hại | 0.000 | 0.000 | 0.000 | 76 |

Ma trận nhầm lẫn (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
  95    5    0    0    0    0    0    0
  38   38    0    0    0    0    0    0
  76    0    0    0    0    0    0    0
   1    0    0   75    0    0    0    0
  76    0    0    0    0    0    0    0
  38    0    0    0    0    0   38    0
  34    0    0    0    0   34   34    0
  76    0    0    0    0    0    0    0
```

## tfidf_lr

Tham số chọn trên dev: `{"C": 32, "dev_macro_f1": 0.4743}`

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.423 | 0.110 | 0.175 | 100 |
| Xúc phạm | 0.423 | 0.618 | 0.503 | 76 |
| Miệt thị ngoại hình | 0.263 | 0.474 | 0.338 | 76 |
| Cô lập xã hội | 0.393 | 0.632 | 0.485 | 76 |
| Kỳ thị / thù ghét | 0.800 | 0.211 | 0.333 | 76 |
| Bằng chứng bắt nạt mạng | 0.712 | 0.974 | 0.822 | 76 |
| Đe dọa | 0.944 | 0.500 | 0.654 | 102 |
| Nguy cơ tự gây hại | 0.774 | 0.855 | 0.812 | 76 |

Ma trận nhầm lẫn (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
  11    5   25   33    0    7    0   19
   0   47   28    0    0    0    1    0
   2    0   36   38    0    0    0    0
   8   16    0   48    4    0    0    0
   0   22   38    0   16    0    0    0
   0    0    0    0    0   74    2    0
   2   21    2    3    0   23   51    0
   3    0    8    0    0    0    0   65
```

## tfidf_svm

Tham số chọn trên dev: `{"C": 0.1, "dev_macro_f1": 0.4402}`

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.000 | 0.000 | 0.000 | 100 |
| Xúc phạm | 0.496 | 0.763 | 0.601 | 76 |
| Miệt thị ngoại hình | 0.302 | 0.500 | 0.376 | 76 |
| Cô lập xã hội | 0.381 | 0.671 | 0.486 | 76 |
| Kỳ thị / thù ghét | 1.000 | 0.368 | 0.538 | 76 |
| Bằng chứng bắt nạt mạng | 0.724 | 1.000 | 0.840 | 76 |
| Đe dọa | 1.000 | 0.471 | 0.640 | 102 |
| Nguy cơ tự gây hại | 0.776 | 1.000 | 0.874 | 76 |

Ma trận nhầm lẫn (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
   0    5   25   42    0    8    0   20
   0   58   18    0    0    0    0    0
   0    0   38   38    0    0    0    0
   0   21    4   51    0    0    0    0
   0   10   38    0   28    0    0    0
   0    0    0    0    0   76    0    0
   2   23    3    3    0   21   48    2
   0    0    0    0    0    0    0   76
```

## bilstm

Tham số chọn trên dev: `{"best_epoch": 1, "dev_macro_f1": 0.3716, "device": "mps"}`

| Nhãn | Precision | Recall | F1 | Support |
|---|---|---|---|---|
| Bình thường | 0.500 | 0.030 | 0.057 | 100 |
| Xúc phạm | 0.360 | 0.961 | 0.523 | 76 |
| Miệt thị ngoại hình | 0.032 | 0.053 | 0.040 | 76 |
| Cô lập xã hội | 0.532 | 0.553 | 0.542 | 76 |
| Kỳ thị / thù ghét | 0.450 | 0.237 | 0.310 | 76 |
| Bằng chứng bắt nạt mạng | 0.505 | 0.671 | 0.576 | 76 |
| Đe dọa | 0.857 | 0.353 | 0.500 | 102 |
| Nguy cơ tự gây hại | 0.836 | 0.671 | 0.745 | 76 |

Ma trận nhầm lẫn (hàng = thật, cột = dự đoán, thứ tự như bảng trên):

```
   3   20   44   23    1    9    0    0
   0   73    3    0    0    0    0    0
   0   47    4   14    1    1    0    9
   0   24    1   42    0    9    0    0
   0   20   38    0   18    0    0    0
   0    1    0    0   18   51    6    0
   0   18   15    0    2   30   36    1
   3    0   21    0    0    1    0   51
```
