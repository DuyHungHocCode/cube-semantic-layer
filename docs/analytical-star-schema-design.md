# Thiết Kế Star Schema Phục Vụ Phân Tích Synthea

## 1. Mục Tiêu Và Phạm Vi

Tài liệu này định nghĩa mô hình dimension/fact cho schema `product`, dựa trên:

- Phân tích 18 file Synthea trong [`synthea_analysis.md`](synthea_analysis.md).
- Mô hình quan hệ chuẩn hóa tại tầng `stg` trong [`relational_schema_design.md`](relational_schema_design.md).
- Quan hệ giữa các thực thể trong [`erd.md`](erd.md).
- Nhu cầu truy vấn qua Cube Core và chuẩn bị metadata cho LLM text-to-SQL trong tương lai.

Tầng `stg` là nguồn dữ liệu chuẩn hóa, typed và có lineage. Tầng `product` là mô hình phân tích dạng **fact constellation**: nhiều fact có grain riêng, dùng chung các conformed dimension.

Thiết kế bao phủ cả 18 file nhưng triển khai theo ba giai đoạn:

1. **Core Analytics:** bệnh nhân, lượt khám, chẩn đoán, thuốc, quan sát và thủ thuật.
2. **Journey, Billing và Clinical mở rộng:** tái nhập viện, claim, bảo hiểm, dị ứng, care plan, tiêm chủng, thiết bị, vật tư và hình ảnh.
3. **Advanced Analytics:** snapshot bệnh nhân theo tháng, đồng mắc và đồng kê thuốc.

Không xây một fact tổng hợp duy nhất. Không join trực tiếp các fact khác grain để cộng measure vì sẽ gây fan-out và đếm trùng.

## 2. Nguyên Tắc Thiết Kế Bắt Buộc

### 2.1. Grain và nguồn sự thật

1. Mỗi fact phải công bố grain bằng câu “một dòng cho...”.
2. Một fact chỉ chứa measure ở đúng grain đã công bố.
3. Mỗi nhóm chi phí phải chỉ rõ nguồn sự thật:
   - Chi phí encounter: `stg.nt_luot_kham`.
   - Chi phí thuốc: `stg.ls_don_thuoc`.
   - Chi phí thủ thuật: `stg.ls_thu_thuat`.
   - Charge/payment billing: `stg.tt_giao_dich`.
4. Không cộng các nguồn trên thành “tổng chi phí y tế” nếu chưa chứng minh chúng không chồng lặp.

### 2.2. Khóa

- Dimension dùng surrogate key `BIGINT`, đồng thời giữ natural key UUID/code để lineage.
- Fact có UUID nguồn dùng UUID đó làm business key ổn định.
- Event không có UUID nguồn dùng `hash_nguon` deterministic làm business key bền vững qua reload.
- Identity key tại staging không được coi là business key ổn định vì staging có thể bị `TRUNCATE` và nạp lại.
- Fact có thể có surrogate key vật lý, nhưng phải có unique constraint trên business key ổn định.
- Code chỉ unique trong code system; natural key của concept là `(he_thong_ma, gia_tri_ma)`.

### 2.3. Thành viên không xác định

Mỗi dimension phải có các member kỹ thuật:

| Surrogate key | Ý nghĩa |
|---:|---|
| `0` | Không xác định hoặc không map được |
| `-1` | Không áp dụng |

FK dimension trong fact ưu tiên `NOT NULL` và dùng member kỹ thuật thay vì để NULL. Natural key nguồn vẫn được giữ riêng và có thể NULL để audit. Ví dụ observation không có encounter không bị loại khỏi fact; `luot_kham_id` degenerate có thể NULL nhưng các dimension khác vẫn dùng member phù hợp.

### 2.4. Slowly Changing Dimension

MVP sử dụng **SCD Type 1** cho bệnh nhân, tổ chức, nhân viên và bảo hiểm vì dataset hiện là một snapshot Synthea.

- Giá trị mới ghi đè giá trị cũ khi reload.
- Không tuyên bố hỗ trợ phân tích lịch sử thay đổi địa chỉ hoặc tổ chức của provider.
- Lịch sử bảo hiểm phải lấy từ `fact_giai_doan_bao_hiem`, không suy ra từ trạng thái hiện tại của `dim_bao_hiem`.
- Nếu sau này ingest nhiều snapshot theo thời gian, phải thiết kế SCD Type 2 riêng trước khi thay đổi semantic layer.

### 2.5. Thời gian

- Timestamp lưu bằng `TIMESTAMPTZ` theo UTC.
- Ngày sự kiện được suy ra sau khi chuẩn hóa timezone.
- `dim_ngay.ngay_sk` là số nguyên `YYYYMMDD`.
- Mọi fact có timestamp phải giữ cả timestamp gốc đã chuẩn hóa và FK ngày phục vụ báo cáo.
- Tuổi được tính tại ngày sự kiện; không lưu “tuổi hiện tại” cố định trong `dim_benh_nhan`.
- Với trạng thái active, mọi duration phải công bố `ngay_du_lieu_chot` hoặc ngày tham chiếu.

### 2.6. Measure và tỷ lệ

- Count fact có thể dùng cột hằng `so_su_kien = 1`, nhưng Cube vẫn ưu tiên `count_distinct` business key khi truy vấn qua bridge.
- Tỷ lệ và trung bình là non-additive; không cộng hoặc lấy trung bình đơn giản trên tỷ lệ từng dòng.
- Fact lưu numerator và denominator. Cube tính tỷ lệ theo công thức tổng hợp, ví dụ:

```text
ty_le_bao_phu = SUM(tien_bh_chi_tra) / NULLIF(SUM(tong_chi_phi_claim), 0)
```

### 2.7. Chất lượng và diễn giải

- Coverage bằng 0 là giá trị quan sát được, không đổi thành NULL.
- Outstanding bằng 0 không chứng minh không có nợ trong thực tế.
- Condition có `STOP IS NULL` chỉ có nghĩa chưa ghi nhận ngày kết thúc trong dataset.
- Metric bệnh mặc định chỉ tính concept được phân loại `disorder`.
- Dữ liệu synthetic không dùng để suy luận prevalence hoặc hiệu quả điều trị ngoài phạm vi mô phỏng.

## 3. Mô Hình Tổng Thể

```text
                         dim_ngay
                            │
dim_benh_nhan ───< fact_luot_kham >─── dim_to_chuc
       │                  │   │         dim_nhan_vien
       │                  │   └──────── dim_bao_hiem
       │                  └──────────── dim_loai_kham
       │
       ├──< fact_chan_doan >─────────── dim_chan_doan
       ├──< fact_ke_don_thuoc >──────── dim_thuoc
       ├──< fact_quan_sat >──────────── dim_quan_sat
       ├──< fact_thu_thuat >─────────── dim_thu_thuat
       ├──< fact_giai_doan_bao_hiem >── dim_bao_hiem
       ├──< fact_yeu_cau >───────────── dim_khoa
       │          └──< fact_giao_dich_claim >── dim_dich_vu_thanh_toan
       ├──< fact_chuyen_tiep_luot_kham
       ├──< fact_tai_nhap_vien
       └──< fact_ho_so_benh_nhan_thang
```

Clinical mở rộng tiếp tục dùng chung bệnh nhân, lượt khám, ngày và concept nhưng có fact riêng để giữ đúng grain.

## 4. Conformed Dimension

### 4.1. `product.dim_ngay`

**Grain:** Một dòng cho một ngày.

| Cột | Kiểu đề xuất | Ý nghĩa |
|---|---|---|
| `ngay_sk` | INTEGER PK | Khóa dạng `YYYYMMDD` |
| `ngay_day_du` | DATE UNIQUE NOT NULL | Ngày đầy đủ |
| `ngay_trong_thang` | SMALLINT | Ngày trong tháng |
| `thu_trong_tuan` | SMALLINT | Thứ tự ngày ISO trong tuần |
| `ten_thu` | VARCHAR(20) | Tên thứ tiếng Việt |
| `tuan_iso` | SMALLINT | Tuần ISO |
| `thang` | SMALLINT | Tháng |
| `ten_thang` | VARCHAR(20) | Tên tháng tiếng Việt |
| `quy` | SMALLINT | Quý |
| `nam` | SMALLINT | Năm |
| `mua` | VARCHAR(20) | Mùa, nếu dùng cho phân tích |
| `la_cuoi_tuan` | BOOLEAN | Cờ cuối tuần |

Phạm vi ngày phải bao phủ từ ngày nhỏ nhất đến ngày lớn nhất của toàn bộ source, cộng khoảng dự phòng được công bố. Có một member `ngay_sk = 0` cho ngày không xác định; `ngay_sk = -1` cho ngày không áp dụng.

### 4.2. `product.dim_benh_nhan`

**Grain:** Một dòng cho một bệnh nhân Synthea, SCD Type 1.

Các cột chính:

- `bn_sk`, `benh_nhan_id`.
- `ngay_sinh_sk`, `ngay_tu_vong_sk`.
- Họ tên, giới tính, chủng tộc nguồn, dân tộc và tình trạng hôn nhân.
- `dia_ly_cu_tru_sk`, nơi sinh.
- `co_ghi_nhan_tu_vong`.
- `tong_chi_phi_yte_bao_cao`, `tong_tien_bh_bao_cao` chỉ để reconciliation.

Không lưu tuổi hiện tại hoặc nhóm tuổi hiện tại làm thuộc tính phân tích chính. Tuổi và nhóm tuổi phải được tính tại fact hoặc ngày tham chiếu của truy vấn.

### 4.3. `product.dim_dia_ly`

**Grain:** Một tổ hợp `(bang, quan_huyen, thanh_pho, ma_buu_dien)` đã chuẩn hóa NULL.

Các cột chính: `dia_ly_sk`, bang, quận/huyện, thành phố, mã bưu điện, vĩ độ/kinh độ đại diện và mức đầy đủ địa lý.

- Không dùng tọa độ chính xác làm natural key.
- Tọa độ đại diện có thể lấy centroid hoặc giá trị đã làm tròn theo quy tắc công bố.
- Vì ZIP thiếu nhiều, báo cáo nên ưu tiên quận/huyện và thành phố.
- Bang ít có khả năng phân biệt vì dataset tập trung tại Massachusetts.

### 4.4. `product.dim_to_chuc`

**Grain:** Một tổ chức/cơ sở y tế, SCD Type 1.

Các cột chính: `to_chuc_sk`, `to_chuc_id`, tên, địa chỉ, `dia_ly_sk`, số điện thoại và loại cơ sở nếu có mapping tin cậy.

`doanh_thu_bao_cao` và `so_luot_phuc_vu_bao_cao` chỉ dùng để reconciliation; không expose như measure additive chính.

### 4.5. `product.dim_nhan_vien`

**Grain:** Một provider/nhân viên, SCD Type 1.

Các cột chính: `nhan_vien_sk`, `nhan_vien_id`, `to_chuc_sk`, tên, giới tính và chuyên khoa nguồn. Chuyên khoa provider không đồng nghĩa với khoa/phòng trên claim.

### 4.6. `product.dim_bao_hiem`

**Grain:** Một payer, SCD Type 1.

Các cột chính: `bao_hiem_sk`, `bh_id`, tên bảo hiểm, loại `government/commercial/none/unknown` và bang trụ sở. Aggregate từ file payers chỉ dùng để reconciliation.

### 4.7. `product.dim_loai_kham`

**Grain:** Một loại encounter.

| Cột | Ý nghĩa |
|---|---|
| `loai_kham_sk` | Surrogate key |
| `ma_loai_kham` | wellness, ambulatory, emergency... |
| `ten_loai_kham` | Tên tiếng Việt |
| `nhom_noi_ngoai_tru` | nội trú, ngoại trú, cấp cứu, dự phòng, tại nhà, từ xa |
| `la_noi_tru` | TRUE với inpatient |
| `la_cap_cuu` | TRUE với emergency |

### 4.8. `product.dim_chan_doan`

**Grain:** Một mã chẩn đoán trong một hệ thống mã và domain sử dụng.

Natural key đề xuất: `(he_thong_ma, ma_chan_doan, ma_mien)`.

Các cột chính:

- `chan_doan_sk`, `kn_id`, hệ thống mã, mã và tên chuẩn.
- Domain: condition lâm sàng, claim diagnosis, medication reason hoặc procedure reason.
- `lop_ngu_nghia`: disorder, finding, social_history, symptom hoặc unknown.
- Nhóm bệnh chuẩn hóa.
- `la_benh_thuc_su`, `la_man_tinh_theo_danh_muc`.
- Nguồn phân loại và độ tin cậy.

Không gộp chẩn đoán lâm sàng và chẩn đoán billing thành cùng một metric. Mã claim chưa xác định được code system phải map về member “không xác định hệ thống mã”, đồng thời giữ mã nguồn.

### 4.9. `product.dim_thuoc`

**Grain:** Một mã thuốc RxNorm.

Các cột chính: `thuoc_sk`, `kn_id`, mã RxNorm, tên thuốc, hoạt chất, hàm lượng, dạng bào chế, nhóm thuốc và generic/brand nếu mapping đáng tin cậy.

Không gọi dimension là `dim_don_thuoc`; một row dimension đại diện loại thuốc, không đại diện sự kiện kê đơn.

### 4.10. `product.dim_quan_sat`

**Grain:** Một mã observation/LOINC.

Các cột chính: `quan_sat_sk`, `kn_id`, hệ thống mã, mã observation, tên chuẩn và nhóm observation chuẩn hóa nếu mapping ổn định.

Category, value type và đơn vị quan sát có thể thay đổi theo event, vì vậy chúng được lưu tại `fact_quan_sat`, không đưa vào natural key của dimension.

### 4.11. `product.dim_thu_thuat`

**Grain:** Một mã thủ thuật trong một hệ thống mã.

Các cột chính: `thu_thuat_sk`, `kn_id`, hệ thống mã, mã, tên, nhóm và phân loại screening/assessment/counseling/therapy/surgery nếu có mapping tin cậy. Không mặc định mọi procedure là phẫu thuật.

### 4.12. Dimension billing

#### `product.dim_khoa`

**Grain:** Một mã khoa/phòng trên claim. Giữ mã và tên nguồn; tên thân thiện chỉ được thêm khi có mapping nghiệp vụ.

#### `product.dim_loai_claim`

**Grain:** Một loại claim. Giữ mã nguồn, tên tiếng Việt và nhóm claim chuẩn hóa.

#### `product.dim_dich_vu_thanh_toan`

**Grain:** Một mã dịch vụ billing trong một hệ thống mã.

Không mặc định `PROCEDURECODE` là HCPCS/CPT. Dimension phải giữ hệ thống mã, mã nguồn, tên dịch vụ, nhóm dịch vụ và provenance xác định hệ thống mã.

### 4.13. Dimension clinical mở rộng

Các dimension sau chỉ tạo khi triển khai fact tương ứng:

| Dimension | Grain |
|---|---|
| `dim_tac_nhan_di_ung` | Một mã tác nhân dị ứng trong code system |
| `dim_phan_ung_di_ung` | Một mã phản ứng dị ứng |
| `dim_vac_xin` | Một mã CVX |
| `dim_thiet_bi` | Một mã loại thiết bị SNOMED; UDI nằm trong fact |
| `dim_vat_tu` | Một mã vật tư SNOMED |
| `dim_phuong_thuc_chup` | Một modality DICOM |
| `dim_vi_tri_co_the` | Một mã body site SNOMED |

Không tạo dimension riêng nếu chỉ có vài giá trị ổn định và không cần hierarchy; có thể dùng degenerate dimension trong fact để tránh over-modeling.

## 5. Fact Core Analytics

### 5.1. `product.fact_luot_kham`

**Grain:** Một dòng cho một encounter, business key `luot_kham_id`.

| Nhóm | Cột chính |
|---|---|
| Khóa | `luot_kham_sk`, `luot_kham_id`, `bn_sk`, `to_chuc_sk`, `nhan_vien_sk`, `bao_hiem_sk`, `loai_kham_sk` |
| Thời gian | `ngay_bat_dau_sk`, `ngay_ket_thuc_sk`, `thoi_diem_bat_dau`, `thoi_diem_ket_thuc` |
| Đặc điểm | `tuoi_tai_luot_kham`, `nhom_tuoi_tai_luot_kham`, `so_thu_tu_luot_kham`, `la_luot_dau` |
| Measure | `so_luot_kham`, `thoi_gian_kham_phut`, `so_ngay_nam_vien` |
| Tài chính | `chi_phi_co_ban`, `tong_chi_phi_claim`, `tien_bh_chi_tra`, `tien_tu_tra` |

Quy tắc:

- `so_luot_kham = 1`.
- `so_thu_tu_luot_kham` được sắp theo `(thoi_diem_bat_dau, thoi_diem_ket_thuc, luot_kham_id)` để deterministic.
- `la_luot_dau = TRUE` khi số thứ tự bằng 1 trong toàn bộ phạm vi lịch sử đã nạp.
- Không cần lưu `la_tai_kham`; có thể suy ra `so_thu_tu_luot_kham > 1`.
- `so_ngay_nam_vien` chỉ có ý nghĩa cho inpatient; ngoài inpatient dùng `-1/NULL` theo semantic convention đã công bố.
- `tien_tu_tra = tong_chi_phi_claim - tien_bh_chi_tra`, nhưng quality check phải ghi nhận trường hợp âm thay vì âm thầm sửa dữ liệu.
- Không lưu `ty_le_bao_phu` như additive measure; Cube tính từ tổng numerator/denominator.

### 5.2. `product.fact_chan_doan`

**Grain:** Một condition event từ `stg.ls_chan_doan`.

| Nhóm | Cột chính |
|---|---|
| Khóa | `cd_sk`, `hash_nguon`, `cd_id_ky_nap`, `bn_sk`, `luot_kham_sk`, `chan_doan_sk` |
| Thời gian | `ngay_bat_dau_sk`, `ngay_ket_thuc_sk`, `ngay_du_lieu_chot_sk` |
| Đặc điểm | tuổi và nhóm tuổi tại chẩn đoán, `la_hoat_dong_tai_ngay_chot`, `la_benh_thuc_su`, `la_man_tinh` |
| Measure | `so_chan_doan`, `thoi_gian_benh_ngay_tai_ngay_chot` |

Quy tắc:

- `hash_nguon` là business key ổn định; `cd_id` staging chỉ dùng audit kỳ nạp.
- `so_chan_doan = 1`.
- Disease measure mặc định lọc `la_benh_thuc_su = TRUE`.
- `la_man_tinh` lưu kèm `nguon_xac_dinh_man_tinh`: danh mục chuyên môn hoặc duration trên 365 ngày.
- Trạng thái active và duration phải gắn với `ngay_du_lieu_chot`.

### 5.3. `product.fact_ke_don_thuoc`

**Grain:** Một dòng thuốc được kê từ `stg.ls_don_thuoc`.

| Nhóm | Cột chính |
|---|---|
| Khóa | `ke_don_sk`, `hash_nguon`, `dt_id_ky_nap`, `bn_sk`, `luot_kham_sk`, `thuoc_sk`, `chan_doan_ly_do_sk`, `bao_hiem_sk` |
| Thời gian | ngày/timestamp bắt đầu và kết thúc, `ngay_du_lieu_chot_sk` |
| Đặc điểm | tuổi khi kê, `la_dang_su_dung_tai_ngay_chot` |
| Measure | `so_lan_ke`, `so_lan_cap`, `so_ngay_su_dung`, `chi_phi_co_ban`, `tong_chi_phi`, `tien_bh_chi_tra` |

`so_lan_ke = 1`. Không gọi measure là “số đơn thuốc” nếu không có ID đơn chứa nhiều dòng thuốc. Metric thay thế là số thuốc được kê hoặc số thuốc trên lượt khám.

### 5.4. `product.fact_quan_sat`

**Grain:** Một observation của bệnh nhân tại một thời điểm.

| Nhóm | Cột chính |
|---|---|
| Khóa | `quan_sat_event_sk`, `hash_nguon`, `xn_id_ky_nap`, `bn_sk`, `luot_kham_sk`, `quan_sat_sk` |
| Thời gian | `ngay_do_sk`, `thoi_diem_do` |
| Kết quả | `gia_tri_so`, `gia_tri_chu`, `gia_tri_nguon` |
| Phân loại | `ma_nhom_quan_sat`, `ma_kieu_gia_tri`, `ma_don_vi` |
| Đặc điểm | tuổi khi đo, `la_bat_thuong`, `nguon_nguong_tham_chieu` |
| Measure | `so_quan_sat` |

Quy tắc:

- Bổ sung `hash_nguon` deterministic tại staging trước khi incremental load.
- `so_quan_sat = 1`.
- `so_xet_nghiem` chỉ tính category `laboratory`.
- Vital signs, survey và social history có measure riêng hoặc filter bắt buộc.
- `la_bat_thuong = NULL` khi chưa có ngưỡng tin cậy theo LOINC, đơn vị, giới tính và tuổi.
- Observation không có encounter vẫn được giữ; `luot_kham_sk = 0` và `luot_kham_id = NULL`.
- Không tự động quy đổi đơn vị nếu chưa có bảng conversion được kiểm thử.

### 5.5. `product.fact_thu_thuat`

**Grain:** Một procedure event từ `stg.ls_thu_thuat`.

Các cột chính: surrogate key, `hash_nguon`, ID staging theo kỳ nạp, bệnh nhân, lượt khám, thủ thuật, reason diagnosis, ngày/timestamp bắt đầu-kết thúc, tuổi tại sự kiện, `so_thu_thuat = 1`, thời gian thực hiện và chi phí cơ bản.

## 6. Hành Trình Bệnh Nhân Và Tái Nhập Viện

### 6.1. `product.fact_chuyen_tiep_luot_kham`

**Grain:** Một encounter và encounter kế tiếp bất kỳ của cùng bệnh nhân.

Các cột chính:

- `chuyen_tiep_sk`, `bn_sk`.
- Lượt khám trước/sau và các dimension role-playing tương ứng.
- Thời điểm kết thúc trước, bắt đầu sau.
- Khoảng cách giờ/ngày.
- `la_chong_lan`, `la_cung_to_chuc`, `la_tai_kham_30_ngay`.
- `la_nhap_vien_sau_kham_24h`, `la_nhap_vien_sau_kham_48h`.

Quy tắc sắp thứ tự deterministic giống `fact_luot_kham`. Encounter chồng lấn được giữ và đánh dấu, không coi khoảng cách âm là tái khám hợp lệ.

### 6.2. `product.fact_tai_nhap_vien`

**Grain:** Một encounter nội trú index và encounter nội trú kế tiếp của cùng bệnh nhân.

Fact này tách riêng vì “encounter kế tiếp bất kỳ” có thể là outpatient và làm bỏ sót inpatient kế tiếp.

Các cột chính:

- `tai_nhap_vien_sk`, `bn_sk`.
- `luot_noi_tru_goc_sk`, `luot_noi_tru_tiep_sk`.
- Cơ sở và ngày xuất viện/nhập viện role-playing.
- `so_gio_den_noi_tru_tiep`, `so_ngay_den_noi_tru_tiep`.
- `la_tai_nhap_vien_7_ngay`, `la_tai_nhap_vien_30_ngay`, `la_cung_to_chuc`.
- `co_luot_noi_tru_tiep_theo`.

Định nghĩa mặc định:

```text
Tái nhập viện 30 ngày = inpatient kế tiếp bắt đầu sau thời điểm kết thúc
của inpatient index và không quá 30 ngày.
```

- Không yêu cầu hai inpatient phải liền kề trong chuỗi toàn bộ encounter.
- Encounter nội trú chồng lấn hoặc bắt đầu trước khi lần trước kết thúc không được tính là readmission.
- Dataset không đủ dữ liệu để phân biệt planned/unplanned readmission; metric phải ghi rõ là readmission suy diễn.
- Denominator là số inpatient index đủ điều kiện có thời điểm kết thúc, không phải tổng bệnh nhân.

## 7. Fact Billing Và Bảo Hiểm

### 7.1. `product.fact_yeu_cau`

**Grain:** Một claim từ `stg.tt_yeu_cau`, business key `yeu_cau_id`.

Các cột chính:

- Bệnh nhân, encounter, khoa, loại claim, provider gửi và provider giám sát.
- Ngày dịch vụ và trạng thái tổng hợp.
- `so_yeu_cau = 1`, `so_chan_doan_claim`.
- Tổng charge, payment, transfer, adjustment và outstanding được tổng hợp từ transaction.
- `ngay_du_lieu_chot_sk` nếu lưu số dư trạng thái.

Một encounter có thể có nhiều claim; không đặt unique constraint trên encounter. Tổng transaction trong fact claim là aggregate tiện dụng, phải reconciliation với `fact_giao_dich_claim` và không được cộng lại với chính transaction trong cùng view.

### 7.2. `product.fact_trach_nhiem_claim`

**Grain:** Một claim và một vai trò trách nhiệm: primary, secondary hoặc patient.

Các cột chính: claim, bệnh nhân, bảo hiểm, loại claim, vai trò trách nhiệm, trạng thái, tiền còn nợ, ngày gửi bill cuối và `so_trach_nhiem = 1`.

### 7.3. `product.fact_giao_dich_claim`

**Grain:** Một transaction từ `stg.tt_giao_dich`, business key `gdich_id`.

Các cột chính:

- Claim, encounter, bệnh nhân, cơ sở, provider và dịch vụ billing.
- Ngày/timestamp bắt đầu-kết thúc dịch vụ.
- Loại giao dịch và phương thức thanh toán.
- Số tiền, số đơn vị, đơn giá, payment, adjustment, transfer và outstanding.
- ID transaction transfer-out liên quan.

Đây là nguồn sự thật cho charge/payment billing. Mỗi loại tiền phải có measure lọc theo `loai_gdich`; không cộng `so_tien` của CHARGE, PAYMENT và TRANSFER thành một tổng không có ngữ nghĩa.

### 7.4. `product.fact_giai_doan_bao_hiem`

**Grain:** Một giai đoạn coverage của một bệnh nhân.

Các cột chính: `giai_doan_sk`, business key deterministic, bệnh nhân, ngày/timestamp bắt đầu-kết thúc, bảo hiểm chính/phụ, quyền sở hữu, mã thành viên, tên chủ sở hữu và `so_giai_doan = 1`.

Fact này phục vụ lịch sử coverage, số member-month suy ra và payer transition. Không dùng `dim_bao_hiem` để suy ra lịch sử.

## 8. Bridge Billing

### 8.1. `product.bridge_luot_kham_khoa`

**Grain:** Một encounter và một khoa xuất hiện qua claim.

Các cột chính: lượt khám, khoa, số claim của khoa trong encounter và `trong_so_phan_bo`. Nếu một encounter có nhiều khoa:

```text
trong_so_phan_bo = 1 / số khoa duy nhất của encounter
```

Số lượt khám theo khoa dùng `COUNT(DISTINCT luot_kham_id)` hoặc tổng trọng số tùy metric đã công bố.

### 8.2. `product.bridge_giao_dich_chan_doan`

**Grain:** Một transaction và một chẩn đoán claim hợp lệ được transaction tham chiếu.

Các cột chính: transaction, claim, chẩn đoán, vị trí tham chiếu và `trong_so_phan_bo`.

```text
trong_so_phan_bo = 1 / số chẩn đoán hợp lệ của transaction
chi_phi_phan_bo = charge của transaction × trong_so_phan_bo
```

- Chỉ phân bổ transaction loại CHARGE khi tính chi phí theo bệnh.
- Tổng `chi_phi_phan_bo` của một transaction phải bằng charge gốc trong tolerance làm tròn.
- Mã chẩn đoán không map được vẫn phải có member unknown để không làm mất charge.

## 9. Clinical Mở Rộng Cho Đủ 18 File

### 9.1. `product.fact_ke_hoach_cham_soc`

**Grain:** Một care plan từ `stg.ls_ke_hoach_cs`.

Giữ bệnh nhân, encounter, phương pháp chăm sóc, reason diagnosis, ngày bắt đầu-kết thúc, trạng thái tại ngày chốt, duration và `so_ke_hoach = 1`.

### 9.2. `product.fact_di_ung`

**Grain:** Một allergy/intolerance event.

Giữ business key deterministic, bệnh nhân, encounter phát hiện, tác nhân, ngày ghi nhận, loại allergy/intolerance, category và `so_di_ung = 1`.

#### `product.bridge_di_ung_phan_ung`

**Grain:** Một allergy event và một phản ứng được ghi nhận.

Giữ thứ tự phản ứng, mã/tên phản ứng và mức độ nghiêm trọng. Không nhân số dị ứng khi một dị ứng có hai phản ứng; Cube đếm distinct business key dị ứng.

### 9.3. `product.fact_tiem_chung`

**Grain:** Một lần tiêm vaccine.

Giữ business key deterministic, bệnh nhân, encounter, vaccine, ngày tiêm, tuổi khi tiêm, chi phí cơ bản và `so_mui_tiem = 1`.

### 9.4. `product.fact_thiet_bi_cay`

**Grain:** Một thiết bị được cấy hoặc sử dụng cho bệnh nhân.

Giữ business key deterministic, UDI degenerate, bệnh nhân, encounter, loại thiết bị, ngày cấy/tháo, trạng thái tại ngày chốt và `so_thiet_bi = 1`.

### 9.5. `product.fact_su_dung_vat_tu`

**Grain:** Một dòng sử dụng một loại vật tư trong encounter tại ngày sự kiện.

Giữ business key deterministic, bệnh nhân, encounter, vật tư, ngày sử dụng, số lượng và `so_dong_vat_tu = 1`. Measure chính là `SUM(so_luong)`, không chỉ đếm dòng.

### 9.6. `product.fact_phien_chup`

**Grain:** Một DICOM study/phiên chụp, business key `phien_chup_id`.

Giữ bệnh nhân, encounter, ngày/timestamp chụp, modality, body site, procedure concept, Series UID và `so_phien_chup = 1`. Thêm `so_anh` được tổng hợp từ `stg.ha_anh` để phân tích khối lượng.

Không expose từng DICOM image thành Cube mặc định. `stg.ha_anh` tiếp tục là nguồn chi tiết; chỉ tạo `fact_anh` khi có use case instance-level rõ ràng.

## 10. View Điều Trị Hợp Nhất

`product.vw_dieu_tri` có thể `UNION ALL` các projection chung từ:

- `fact_ke_don_thuoc`;
- `fact_thu_thuat`;
- `fact_ke_hoach_cham_soc`;
- `fact_thiet_bi_cay`.

**Grain:** Một event điều trị chuẩn hóa.

View chỉ chứa thuộc tính chung: business key, bệnh nhân, encounter, loại điều trị, concept điều trị, reason diagnosis, ngày bắt đầu-kết thúc và số event. Không cộng chung chi phí giữa các nguồn. UDI, số lần cấp thuốc hoặc thuộc tính riêng vẫn nằm ở fact gốc.

## 11. Aggregate Và Snapshot Nâng Cao

### 11.1. `product.agg_benh_nhan_benh`

**Grain:** Một bệnh nhân, một bệnh và một `ngay_du_lieu_chot`.

Đây là aggregate, không gọi là bridge vì chứa trạng thái và measure. Các cột chính: ngày ghi nhận đầu/cuối, số event chẩn đoán, active tại ngày chốt, chronic và nguồn xác định chronic.

### 11.2. `product.agg_cap_benh_dong_mac`

**Grain:** Một cặp bệnh không thứ tự trong một kỳ phân tích.

Chỉ giữ `benh_a_sk < benh_b_sk`. Measure gồm số bệnh nhân có cả hai bệnh, support, confidence và lift nếu cần. Cohort, kỳ phân tích và định nghĩa active phải được lưu trong metadata.

### 11.3. `product.agg_cap_thuoc_dong_ke`

**Grain:** Một cặp thuốc không thứ tự trong một định nghĩa cửa sổ kê cùng nhau.

Phải ghi rõ `cung_luot_kham`, `cung_ngay` hoặc `khoang_su_dung_chong_lan`; không trộn các định nghĩa trong cùng metric.

### 11.4. `product.fact_ho_so_benh_nhan_thang`

**Grain:** Một bệnh nhân tại ngày cuối tháng.

Feature có thể gồm:

- Tuổi, nhóm tuổi, giới tính và địa lý tại snapshot.
- Số bệnh active/mãn tính và bệnh mới trong 12 tháng.
- Số encounter, cấp cứu, nội trú trong 30/90/365 ngày.
- Số thuốc active/mới và tổng lần cấp.
- Số observation theo category; số bất thường chỉ khi có ngưỡng tin cậy.
- Chi phí theo từng nguồn chuẩn trong 30/90/365 ngày.
- Số ngày từ encounter gần nhất và số readmission trước snapshot.

Chống data leakage:

- Feature tại cuối tháng chỉ dùng dữ liệu xảy ra trước hoặc tại snapshot.
- Nhãn dự đoán nằm sau snapshot.
- Không dùng ngày tử vong hoặc encounter tương lai để tạo feature quá khứ.

## 12. Định Nghĩa Metric Nghiệp Vụ

| Chỉ tiêu | Định nghĩa |
|---|---|
| Tổng bệnh nhân | `COUNT(DISTINCT bn_sk)` trong cohort |
| Bệnh nhân mới | Encounter đầu tiên trong lịch sử đã nạp nằm trong kỳ |
| Bệnh nhân tái khám | Có encounter trong kỳ và đã có encounter trước kỳ/sự kiện đó |
| Có bệnh nền | Có ít nhất một disorder active tại ngày tham chiếu |
| Số bệnh trên bệnh nhân | Số mã disorder duy nhất trong cohort và thời điểm công bố |
| Lượt khám trên bệnh nhân | Tổng encounter / bệnh nhân có encounter trong cùng phạm vi |
| Tái khám 30 ngày | Encounter kế tiếp hợp lệ bắt đầu trong 30 ngày sau encounter trước |
| Tái nhập viện 30 ngày | Inpatient kế tiếp bắt đầu sau discharge và trong 30 ngày |
| Tỷ lệ tái nhập viện | Index inpatient có readmission / index inpatient đủ điều kiện |
| Thời gian nằm viện | Kết thúc - bắt đầu, chỉ tính inpatient |
| Tỷ lệ bao phủ | Tổng payer coverage / tổng claim cost |
| Chi phí theo bệnh | Charge phân bổ qua bridge transaction-diagnosis |
| Chi phí encounter trung bình | Tổng encounter claim cost / số encounter có cost |
| Số xét nghiệm lab | Observation count với category `laboratory` |
| Số observation | Tổng event trong `fact_quan_sat` |

Ngưỡng 7/30 ngày và 24/48 giờ phải xuất hiện trong tên hoặc metadata metric; không hard-code âm thầm.

## 13. Ánh Xạ 18 File Nguồn Sang Product

| File nguồn | Product chính | Giai đoạn |
|---|---|---:|
| patients | `dim_benh_nhan`, `dim_dia_ly` | 1 |
| encounters | `fact_luot_kham`, journey facts | 1-2 |
| conditions | `fact_chan_doan`, `dim_chan_doan` | 1 |
| medications | `fact_ke_don_thuoc`, `dim_thuoc` | 1 |
| observations | `fact_quan_sat`, `dim_quan_sat` | 1 |
| procedures | `fact_thu_thuat`, `dim_thu_thuat` | 1 |
| organizations | `dim_to_chuc`, `dim_dia_ly` | 1 |
| providers | `dim_nhan_vien` | 1 |
| payers | `dim_bao_hiem` | 1 |
| claims | `fact_yeu_cau`, `fact_trach_nhiem_claim`, billing dimensions | 2 |
| claims_transactions | `fact_giao_dich_claim`, diagnosis bridge | 2 |
| payer_transitions | `fact_giai_doan_bao_hiem` | 2 |
| careplans | `fact_ke_hoach_cham_soc` | 2 |
| allergies | `fact_di_ung`, `bridge_di_ung_phan_ung` | 2 |
| immunizations | `fact_tiem_chung`, `dim_vac_xin` | 2 |
| devices | `fact_thiet_bi_cay`, `dim_thiet_bi` | 2 |
| imaging_studies | `fact_phien_chup`, imaging dimensions | 2 |
| supplies | `fact_su_dung_vat_tu`, `dim_vat_tu` | 2 |

## 14. Khoảng Trống Và Cảnh Báo Dữ Liệu

### Tính được đáng tin cậy trong phạm vi synthetic

- Số bệnh nhân và encounter.
- Phân bố nhân khẩu học và địa lý ở mức dữ liệu có sẵn.
- Encounter theo thời gian, tổ chức và loại khám.
- Bệnh phổ biến sau khi lọc disorder.
- Thuốc, observation, procedure, vaccine và imaging phổ biến.
- Chi phí theo đúng từng nguồn đã công bố.

### Tính được nhưng phải ghi là suy diễn

- Bệnh nhân mới/tái khám.
- Bệnh active/mãn tính.
- Tái khám, nhập viện sau khám và tái nhập viện.
- Đồng mắc và đồng kê thuốc.
- Chi phí theo bệnh/khoa qua phân bổ.
- Observation bất thường sau khi có ngưỡng tham chiếu.

### Không đủ dữ liệu để tính chính xác

- Planned/unplanned readmission.
- Công suất giường bệnh và chuyển viện thực tế.
- Tỷ lệ điều trị thành công hoặc biến chứng.
- Tử vong theo bệnh viện.
- Chi phí lab trực tiếp nếu chưa map được billing service.
- Số thuốc trung bình trên một đơn thuốc thực sự.
- Outcome lâm sàng chuẩn để đánh giá hiệu quả điều trị.

Các cảnh báo cụ thể:

1. Khoảng một nửa condition là finding/social history.
2. Observation không đồng nghĩa với xét nghiệm.
3. Một phần observation không có encounter.
4. Một encounter có thể có nhiều claim.
5. Coverage bằng 0 xuất hiện nhiều và không đồng nghĩa denial.
6. Claim diagnosis chưa được đảm bảo thuộc một code system duy nhất.
7. Outstanding gần như luôn bằng 0 và claim status ít biến thiên.
8. Imaging raw có nhiều image trên một study; báo cáo phiên chụp phải đếm study ID.

## 15. Quy Tắc Cube Semantic Layer

1. Một cube chính trỏ đến một fact hoặc dimension có grain rõ ràng.
2. Không tạo join vòng giữa các fact.
3. Không expose additive measure từ hai fact khác grain trong cùng view nếu không có cơ chế chống fan-out.
4. Qua bridge hoặc join has-many, dùng `count_distinct` business key hoặc measure trọng số đã thiết kế.
5. Ratio tính bằng tổng numerator chia tổng denominator.
6. Dimension technical ID được ẩn khỏi business view nhưng giữ trong cube gốc để join.
7. Mọi measure phải có description, công thức, grain, filter mặc định, cảnh báo dữ liệu và cửa sổ thời gian.
8. Tách view theo chủ đề: bệnh nhân, encounter, bệnh, thuốc, observation/lab, procedure, billing, insurance, imaging và readmission.
9. Không gọi toàn bộ observation là lab trong tên measure hoặc câu hỏi mẫu.
10. Unknown member phải hiển thị là “Không xác định”, không bị loại khỏi tổng.

## 16. Kiểm Tra Chất Lượng Bắt Buộc

1. Row count source → staging → product khớp theo grain, có giải thích cho mọi dedup/aggregate.
2. Không NULL hoặc duplicate business key trong fact/dimension.
3. Mọi dimension FK trong fact trỏ đến member hợp lệ, bao gồm member `0/-1`.
4. `hash_nguon` unique theo bảng event không có UUID; nếu raw có duplicate thật, phải có quy tắc thêm số thứ tự nguồn.
5. Ngày bắt đầu không sau ngày kết thúc, trừ exception được quarantine.
6. Chi phí không âm, ngoại trừ loại transaction cho phép theo quy ước.
7. Tổng numerator/denominator của tỷ lệ reconciliation với staging.
8. Tổng trọng số bridge bằng 1 cho mỗi parent được phân bổ.
9. Tổng charge phân bổ theo diagnosis bằng charge nguồn trong tolerance.
10. Readmission không có khoảng cách âm và denominator chỉ gồm index inpatient đủ điều kiện.
11. Tỷ lệ map claim diagnosis theo code system được báo cáo; không âm thầm loại mã unknown.
12. `fact_phien_chup.so_anh` reconciliation với số dòng `stg.ha_anh` theo study.

## 17. Lộ Trình Triển Khai

### Giai đoạn 1: Core Analytics

1. Tạo `dim_ngay` và member kỹ thuật của mọi dimension.
2. Tạo dimension bệnh nhân, địa lý, tổ chức, nhân viên, bảo hiểm và loại khám.
3. Tạo dimension chẩn đoán, thuốc, quan sát và thủ thuật.
4. Ổn định `hash_nguon`, đặc biệt cho observation.
5. Tạo năm fact core.
6. Chạy row count, PK, FK, date, cost và reconciliation.

### Giai đoạn 2: Journey, Billing Và Clinical Mở Rộng

1. Tạo transition fact và readmission fact riêng.
2. Xác định code system của claim diagnosis và billing procedure với provenance.
3. Tạo billing dimensions, facts và bridge.
4. Tạo fact lịch sử bảo hiểm.
5. Tạo fact dị ứng, care plan, tiêm chủng, thiết bị, vật tư và phiên chụp.
6. Kiểm tra phân bổ chi phí, transfer link và imaging grain.

### Giai đoạn 3: Advanced Analytics

1. Tạo `agg_benh_nhan_benh` có ngày chốt.
2. Tạo aggregate cặp bệnh và cặp thuốc với định nghĩa cohort/cửa sổ.
3. Tạo snapshot bệnh nhân-tháng.
4. Kiểm tra data leakage trước mọi mô hình dự đoán.

## 18. Danh Sách Bảng Product Khuyến Nghị

### Giai đoạn 1 — bắt buộc cho MVP

```text
product.dim_ngay
product.dim_benh_nhan
product.dim_dia_ly
product.dim_to_chuc
product.dim_nhan_vien
product.dim_bao_hiem
product.dim_loai_kham
product.dim_chan_doan
product.dim_thuoc
product.dim_quan_sat
product.dim_thu_thuat

product.fact_luot_kham
product.fact_chan_doan
product.fact_ke_don_thuoc
product.fact_quan_sat
product.fact_thu_thuat
```

### Giai đoạn 2 — journey, billing và đủ 18 file

```text
product.dim_khoa
product.dim_loai_claim
product.dim_dich_vu_thanh_toan
product.dim_tac_nhan_di_ung
product.dim_phan_ung_di_ung
product.dim_vac_xin
product.dim_thiet_bi
product.dim_vat_tu
product.dim_phuong_thuc_chup
product.dim_vi_tri_co_the

product.fact_chuyen_tiep_luot_kham
product.fact_tai_nhap_vien
product.fact_yeu_cau
product.fact_trach_nhiem_claim
product.fact_giao_dich_claim
product.fact_giai_doan_bao_hiem
product.fact_ke_hoach_cham_soc
product.fact_di_ung
product.fact_tiem_chung
product.fact_thiet_bi_cay
product.fact_su_dung_vat_tu
product.fact_phien_chup

product.bridge_luot_kham_khoa
product.bridge_giao_dich_chan_doan
product.bridge_di_ung_phan_ung
product.vw_dieu_tri
```

### Giai đoạn 3 — nâng cao

```text
product.agg_benh_nhan_benh
product.agg_cap_benh_dong_mac
product.agg_cap_thuoc_dong_ke
product.fact_ho_so_benh_nhan_thang
```

Thiết kế này giữ `stg` làm nguồn sự thật chuẩn hóa, ổn định grain và lineage của event, hạn chế fan-out trong Cube, đồng thời bao phủ toàn bộ 18 file mà không buộc MVP triển khai mọi domain cùng lúc.
