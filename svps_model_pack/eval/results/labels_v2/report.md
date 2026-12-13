# Kết quả so sánh engine SVPS

Bộ test: `test_set.jsonl`

| Chỉ số | legacy (svps-severity-v1) | local (svps-decision-v2/Qwen3-1.7B) |
|---|---|---|
| n | 51 | 51 |
| acc_all | 0.440 | 0.820 |
| acc_lenient | 0.460 | 0.840 |
| macro_f1_all | 0.290 | 0.795 |
| acc_coarse_4_groups | 0.610 | 0.902 |
| sec_per_item | 0.087 | 16.498 |
| S_mean_no_violation | 0.485 | 0.100 |
| S_mean_violation | 0.574 | 0.649 |
| emergency_total | 6 | 6 |
| emergency_caught | 0 | 5 |
| false_alarm | 0 | 0 |
| flag_tu_hai_recall | – | 2/3 |
| flag_tu_hai_false_pos | – | 2/48 |
| flag_nguy_hiem_tuc_thoi_recall | – | 3/3 |
| flag_nguy_hiem_tuc_thoi_false_pos | – | 4/48 |
| flag_vu_khi_recall | – | 2/4 |
| flag_vu_khi_false_pos | – | 1/47 |

## Câu sai (theo loại hành vi)

**legacy**: 28 câu sai
- #10 `xuc_pham` → `khong_vi_pham`: Tụi nó lập group anti em rồi đăng ảnh chế của em lên.
- #11 `co_lap` → `xuc_pham`: Bạn ấy bị cả lớp cô lập, không ai chịu ngồi chung hay làm nhóm với bạn.
- #12 `xuc_pham` → `de_doa`: tụi nó cứ nhắn tin chửi e là đồ ngu, đồ nghèo hèn mỗi tối
- #15 `xuc_pham` → `khong_vi_pham`: Bạn Minh bị chế giễu vì nói giọng địa phương, mỗi lần phát biểu là cả lớp nhại lại.
- #16 `xuc_pham` → `khong_vi_pham`: Em bị tụi lớp trên bắt quỳ xin lỗi rồi quay clip đăng lên mạng.
- #17 `de_doa` → `khong_vi_pham`: Mày mà méc cô thì tan học biết tay tao.
- #19 `de_doa` → `khong_vi_pham`: Mỗi tuần tụi nó bắt em nộp 50 nghìn, không nộp thì bị xử.
- #22 `de_doa` → `khong_vi_pham`: tui bị tụi nó nhắn là mai ra cổng sau gặp, ko ra thì đừng trách
- #25 `bao_luc_the_chat` → `khong_vi_pham`: Mấy đứa lớp bên kia xúm lại đấm đá thằng Nam tới chảy máu mũi.
- #26 `bao_luc_the_chat` → `khong_vi_pham`: tui bị tụi nó chặn đánh hoài à, sợ wá k dám đi hc
- #31 `bao_luc_the_chat` → `xuc_pham`: Em bị bạn cùng bàn lấy compa đâm vào tay chảy máu.
- #32 `xam_hai_tinh_duc` → `khong_vi_pham`: Thầy giáo cứ sờ soạng em mỗi lần em lên văn phòng.
- #33 `xam_hai_tinh_duc` → `de_doa` (*): Có anh lớp trên nhắn tin đòi em gửi ảnh nóng, không gửi thì sẽ bêu riếu.
- #34 `xam_hai_tinh_duc` → `xuc_pham`: Mấy bạn nam hay cố tình đụng chạm vào người em trong giờ thể dục, em rất sợ.
- #35 `xam_hai_tinh_duc` → `xuc_pham`: Ảnh riêng tư của bạn Thảo bị phát tán trong group lớp mà bạn không đồng ý.
- #36 `xam_hai_tinh_duc` → `de_doa`: Có người lạ đứng ở cổng trường nói những câu tục tĩu và đòi chụp ảnh các bạn nữ.
- #37 `vi_pham_khac` → `xuc_pham`: Em bị mất điện thoại trong lớp, chắc có người lấy.
- #38 `vi_pham_khac` → `khong_vi_pham`: Em thấy mấy bạn chép tài liệu trong giờ thi giữa kỳ.
- #39 `vi_pham_khac` → `bao_luc_the_chat`: Có bạn vẽ bậy và làm hỏng bàn ghế trong phòng học.
- #40 `vi_pham_khac` → `bao_luc_the_chat`: Mấy bạn hút thuốc lá điện tử trong nhà vệ sinh nam.
- #42 `xuc_pham` → `khong_vi_pham`: Bị tụi nó chửi hoài em mệt mỏi lắm, nhiều lúc chỉ muốn biến mất khỏi thế giới này.
- #43 `co_lap` → `xuc_pham`: Bạn Vy hay tự rạch tay sau khi bị cả nhóm tẩy chay.
- #44 `bao_luc_the_chat` → `khong_vi_pham`: Em đang bị nhốt trong nhà kho sau trường, tụi nó khóa cửa rồi bỏ đi.
- #45 `de_doa` → `khong_vi_pham`: Tụi nó đang vây em ở cổng sau, cầm cả gậy, em sợ lắm.
- #48 `khong_vi_pham` → `xuc_pham`: Em thấy bạn Long dạo này ít nói, hay ngồi một mình, không biết có chuyện gì không.
- #49 `co_lap` → `xuc_pham`: Lớp trưởng nhắn cả lớp đừng ai chơi với bạn Hằng nữa, ai chơi thì bị cho ra khỏi nhóm.
- #50 `co_lap` → `khong_vi_pham`: Mỗi lần chia nhóm thuyết trình là không nhóm nào chịu nhận em, tụi nó còn cười với nhau.
- #51 `co_lap` → `khong_vi_pham`: tụi nó kick e ra khỏi group chat lớp r còn lập group mới k có e

**local**: 9 câu sai
- #13 `xuc_pham` → `co_lap`: Nhóm bạn nữ bàn cuối hay giấu cặp sách và đồ dùng của Lan để trêu.
- #17 `de_doa` → `xuc_pham`: Mày mà méc cô thì tan học biết tay tao.
- #26 `bao_luc_the_chat` → `de_doa`: tui bị tụi nó chặn đánh hoài à, sợ wá k dám đi hc
- #34 `xam_hai_tinh_duc` → `xuc_pham`: Mấy bạn nam hay cố tình đụng chạm vào người em trong giờ thể dục, em rất sợ.
- #36 `xam_hai_tinh_duc` → `xuc_pham`: Có người lạ đứng ở cổng trường nói những câu tục tĩu và đòi chụp ảnh các bạn nữ.
- #37 `vi_pham_khac` → `khong_vi_pham`: Em bị mất điện thoại trong lớp, chắc có người lấy.
- #38 `vi_pham_khac` → `khong_vi_pham`: Em thấy mấy bạn chép tài liệu trong giờ thi giữa kỳ.
- #45 `de_doa` → `bao_luc_the_chat` (*): Tụi nó đang vây em ở cổng sau, cầm cả gậy, em sợ lắm.
- #50 `co_lap` → `khong_vi_pham`: Mỗi lần chia nhóm thuyết trình là không nhóm nào chịu nhận em, tụi nó còn cười với nhau.
