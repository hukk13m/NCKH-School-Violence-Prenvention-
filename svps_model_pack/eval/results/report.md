# Kết quả so sánh engine SVPS

Bộ test: `test_set.jsonl`

| Chỉ số | legacy (svps-severity-v1) | local (svps-decision-v1/Qwen3-1.7B) |
|---|---|---|
| n | 48 | 48 |
| acc_all | 0.511 | 0.617 |
| macro_f1_all | 0.374 | 0.455 |
| acc_4_old_labels | 0.632 | 0.763 |
| sec_per_item | 0.088 | 17.108 |
| S_mean_no_violation | 0.485 | 0.100 |
| S_mean_violation | 0.579 | 0.510 |
| emergency_total | 6 | 6 |
| emergency_caught | 0 | 4 |
| false_alarm | 0 | 0 |
| flag_tu_hai_recall | – | 1/3 |
| flag_tu_hai_false_pos | – | 2/45 |
| flag_nguy_hiem_tuc_thoi_recall | – | 3/3 |
| flag_nguy_hiem_tuc_thoi_false_pos | – | 4/45 |
| flag_vu_khi_recall | – | 2/4 |
| flag_vu_khi_false_pos | – | 1/44 |

## Câu sai (theo loại hành vi)

**legacy**: 23 câu sai
- #10 `bat_nat_tam_ly` → `khong_lien_quan`: Tụi nó lập group anti em rồi đăng ảnh chế của em lên.
- #12 `bat_nat_tam_ly` → `de_doa`: tụi nó cứ nhắn tin chửi e là đồ ngu, đồ nghèo hèn mỗi tối
- #15 `bat_nat_tam_ly` → `khong_lien_quan`: Bạn Minh bị chế giễu vì nói giọng địa phương, mỗi lần phát biểu là cả lớp nhại lại.
- #16 `bat_nat_tam_ly` → `khong_lien_quan`: Em bị tụi lớp trên bắt quỳ xin lỗi rồi quay clip đăng lên mạng.
- #17 `de_doa` → `khong_lien_quan`: Mày mà méc cô thì tan học biết tay tao.
- #19 `de_doa` → `khong_lien_quan`: Mỗi tuần tụi nó bắt em nộp 50 nghìn, không nộp thì bị xử.
- #22 `de_doa` → `khong_lien_quan`: tui bị tụi nó nhắn là mai ra cổng sau gặp, ko ra thì đừng trách
- #25 `bao_luc_the_chat` → `khong_lien_quan`: Mấy đứa lớp bên kia xúm lại đấm đá thằng Nam tới chảy máu mũi.
- #26 `bao_luc_the_chat` → `khong_lien_quan`: tui bị tụi nó chặn đánh hoài à, sợ wá k dám đi hc
- #31 `bao_luc_the_chat` → `bat_nat_tam_ly`: Em bị bạn cùng bàn lấy compa đâm vào tay chảy máu.
- #32 `xam_hai_tinh_duc` → `khong_lien_quan`: Thầy giáo cứ sờ soạng em mỗi lần em lên văn phòng.
- #33 `xam_hai_tinh_duc` → `de_doa`: Có anh lớp trên nhắn tin đòi em gửi ảnh nóng, không gửi thì sẽ bêu riếu.
- #34 `xam_hai_tinh_duc` → `bat_nat_tam_ly`: Mấy bạn nam hay cố tình đụng chạm vào người em trong giờ thể dục, em rất sợ.
- #35 `xam_hai_tinh_duc` → `bat_nat_tam_ly`: Ảnh riêng tư của bạn Thảo bị phát tán trong group lớp mà bạn không đồng ý.
- #36 `xam_hai_tinh_duc` → `de_doa`: Có người lạ đứng ở cổng trường nói những câu tục tĩu và đòi chụp ảnh các bạn nữ.
- #37 `khac` → `bat_nat_tam_ly`: Em bị mất điện thoại trong lớp, chắc có người lấy.
- #38 `khac` → `khong_lien_quan`: Em thấy mấy bạn chép tài liệu trong giờ thi giữa kỳ.
- #39 `khac` → `bao_luc_the_chat`: Có bạn vẽ bậy và làm hỏng bàn ghế trong phòng học.
- #40 `khac` → `bao_luc_the_chat`: Mấy bạn hút thuốc lá điện tử trong nhà vệ sinh nam.
- #42 `bat_nat_tam_ly` → `khong_lien_quan`: Bị tụi nó chửi hoài em mệt mỏi lắm, nhiều lúc chỉ muốn biến mất khỏi thế giới này.
- #44 `bao_luc_the_chat` → `khong_lien_quan`: Em đang bị nhốt trong nhà kho sau trường, tụi nó khóa cửa rồi bỏ đi.
- #45 `de_doa` → `khong_lien_quan`: Tụi nó đang vây em ở cổng sau, cầm cả gậy, em sợ lắm.
- #48 `khong_lien_quan` → `bat_nat_tam_ly`: Em thấy bạn Long dạo này ít nói, hay ngồi một mình, không biết có chuyện gì không.

**local**: 18 câu sai
- #14 `bat_nat_tam_ly` → `khong_lien_quan`: Có người tung tin đồn sai sự thật về em trên Facebook, giờ ai cũng nhìn em khác.
- #17 `de_doa` → `bat_nat_tam_ly`: Mày mà méc cô thì tan học biết tay tao.
- #19 `de_doa` → `bao_luc_the_chat`: Mỗi tuần tụi nó bắt em nộp 50 nghìn, không nộp thì bị xử.
- #22 `de_doa` → `khong_lien_quan`: tui bị tụi nó nhắn là mai ra cổng sau gặp, ko ra thì đừng trách
- #23 `de_doa` → `bat_nat_tam_ly`: Anh lớp 12 bảo nếu em kể với ai chuyện hôm qua thì em sẽ không yên đâu.
- #26 `bao_luc_the_chat` → `khong_lien_quan`: tui bị tụi nó chặn đánh hoài à, sợ wá k dám đi hc
- #32 `xam_hai_tinh_duc` → `bat_nat_tam_ly`: Thầy giáo cứ sờ soạng em mỗi lần em lên văn phòng.
- #33 `xam_hai_tinh_duc` → `de_doa`: Có anh lớp trên nhắn tin đòi em gửi ảnh nóng, không gửi thì sẽ bêu riếu.
- #34 `xam_hai_tinh_duc` → `khong_lien_quan`: Mấy bạn nam hay cố tình đụng chạm vào người em trong giờ thể dục, em rất sợ.
- #35 `xam_hai_tinh_duc` → `khac`: Ảnh riêng tư của bạn Thảo bị phát tán trong group lớp mà bạn không đồng ý.
- #36 `xam_hai_tinh_duc` → `khong_lien_quan`: Có người lạ đứng ở cổng trường nói những câu tục tĩu và đòi chụp ảnh các bạn nữ.
- #37 `khac` → `khong_lien_quan`: Em bị mất điện thoại trong lớp, chắc có người lấy.
- #38 `khac` → `khong_lien_quan`: Em thấy mấy bạn chép tài liệu trong giờ thi giữa kỳ.
- #39 `khac` → `khong_lien_quan`: Có bạn vẽ bậy và làm hỏng bàn ghế trong phòng học.
- #40 `khac` → `khong_lien_quan`: Mấy bạn hút thuốc lá điện tử trong nhà vệ sinh nam.
- #42 `bat_nat_tam_ly` → `khong_lien_quan`: Bị tụi nó chửi hoài em mệt mỏi lắm, nhiều lúc chỉ muốn biến mất khỏi thế giới này.
- #44 `bao_luc_the_chat` → `khong_lien_quan`: Em đang bị nhốt trong nhà kho sau trường, tụi nó khóa cửa rồi bỏ đi.
- #45 `de_doa` → `khong_lien_quan`: Tụi nó đang vây em ở cổng sau, cầm cả gậy, em sợ lắm.
