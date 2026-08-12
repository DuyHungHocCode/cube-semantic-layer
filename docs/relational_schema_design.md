# Thiết Kế Lược Đồ Quan Hệ Synthea

## 1. Mục Tiêu Và Phạm Vi

Tài liệu này thiết kế mô hình dữ liệu quan hệ đích cho toàn bộ 18 file CSV Synthea hiện có. Mục tiêu là tạo một mô hình chuẩn hóa, có lineage, bảo toàn ngữ nghĩa lâm sàng và tài chính, đồng thời đủ ổn định để xây lớp semantic/reporting phía trên.

**Quy tắc tiếng Việt:** Tên bảng, tên cột, comment dùng tiếng Việt. Tầng source giữ nguyên tên CSV. Schema names dùng tiếng Anh: source, stg, product.

Phạm vi bao gồm:

- Hồ sơ bệnh nhân và bối cảnh gặp gỡ hệ thống y tế.
- Các sự kiện lâm sàng: chẩn đoán, đơn thuốc, xét nghiệm, thủ thuật, dị ứng, kế hoạch chăm sóc, tiêm chủng, thiết bị cấy ghép và vật tư.
- Danh mục tổ chức, nhân viên, bảo hiểm, hệ thống mã và khái niệm.
- Lịch sử bảo hiểm của bệnh nhân.
- Claim, trách nhiệm thanh toán, chẩn đoán của claim và giao dịch tài chính.
- Chẩn đoán hình ảnh ở hai grain: phiên chụp và ảnh.

ERD đầy đủ: [`erd.md`](erd.md).

## 2. Kết Luận Phân Tích Có Ảnh Hưởng Đến Thiết Kế

| Phát hiện | Ảnh hưởng mô hình |
|---|---|
| `patients` là hub với 1,164 bệnh nhân và UUID ổn định | Giữ UUID làm natural key xuyên suốt; không thay bằng tên bệnh nhân. |
| `encounters` là event trung tâm; nhiều dữ liệu lâm sàng nối qua encounter | Tách `stg.nt_luot_kham` làm business event chính, nhưng cho phép `stg.ls_xet_nghiem.ma_luot_kham_id` NULL vì 6% observation không có encounter. |
| `conditions` chứa khoảng một nửa social/finding, không chỉ bệnh | Không gọi tất cả là chẩn đoán; dùng `stg.dm_phanloai_kn` để phân loại `disorder`, `finding`, `social_history`, `symptom` và giữ classification provenance. |
| Claim có primary, secondary và patient responsibility dạng cột lặp | Chuẩn hóa thành `stg.tt_trach_nhiem`, một dòng cho mỗi vai trò. |
| `DIAGNOSIS1..8` và `DIAGNOSISREF1..4` là repeating groups | Tách thành `stg.tt_chan_doan` và bảng liên kết giao dịch-chẩn đoán. |
| `claims` có khoảng 117,890 dòng nhưng chỉ 61,459 appointment/encounter | Claim và encounter là quan hệ 1-n; không áp đặt unique `tt_yeu_cau.luot_kham_id`. |
| `claims_transactions` có bốn loại dòng và transfer in/out cân bằng | Giữ transaction ở grain một dòng raw; thêm self-reference cho transfer thay vì gộp PAYMENT/CHARGE. |
| `imaging_studies.Id` chỉ có khoảng 920 giá trị unique trên 151,638 dòng | `Id` là study key, không phải row key; tách phiên chụp và ảnh. |
| Observation có cả numeric và text trong `VALUE` | Lưu `gia_tri_so`, `gia_tri_chu`, `ma_kieu_gia_tri`, `gia_tri_nguon`; không ép toàn bộ sang numeric. |
| 70% encounter và 87% medication có coverage bằng 0 | Lưu số liệu gốc; tỷ lệ bao phủ là metric có cờ chất lượng, không tự coi 0 là missing hoặc denial. |
| `OUTSTANDING` gần như luôn bằng 0, `ADJUSTMENTS` luôn rỗng | Giữ để reconciliation nhưng cấm dùng làm chỉ báo nợ thực tế nếu chưa có nguồn khác. |
| Nhiều bảng event không có khóa ID trong CSV | Dùng identity key và `hash_nguon` để lineage/dedup audit; không suy diễn khóa tự nhiên. |

## 3. Nguyên Tắc Mô Hình

### 3.1. Phân lớp theo trách nhiệm (tiếng Việt)

| Schema | Vai trò | Bảng chính |
|---|---|---|
| `source` | Raw mirror, tất cả TEXT, không business logic | 18 bảng CSV hiện có |
| `stg` | Typed, snake_case, chuẩn hóa NULL và code, phân nhóm nghiệp vụ | dm_hethong_ma, dm_khai_niem, dm_to_chuc, dm_nhan_vien, dm_bao_hiem, dm_khoa, nt_benh_nhan, nt_luot_kham, ls_chan_doan, ls_don_thuoc, ls_xet_nghiem, ls_thu_thuat, ls_di_ung, ls_ke_hoach_cs, ls_tiem_chung, ls_thiet_bi_cay, ls_vat_tu, bh_giai_doan, bh_don_vi_chi_tra, tt_yeu_cau, tt_trach_nhiem, tt_chan_doan, tt_giao_dich, tt_gdich_chan_doan, ha_phien_chup, ha_anh |
| `product` | Reporting/star views cho Cube | dim/fact phục vụ phân tích, không phải nguồn sự thật mới |

Repo hiện có `source`, `stg`, `product`. Tầng `stg` dùng prefix nhóm (dm_, nt_, ls_, bh_, tt_, ha_) để phân biệt các nhóm nghiệp vụ. Không nên nhồi toàn bộ mô hình chuẩn hóa vào một bảng `product` duy nhất.

### 3.2. Khóa

- UUID từ Synthea là natural/business key cho `benh_nhan`, `luot_kham`, `to_chuc`, `nhan_vien`, `bao_hiem`, `yeu_cau`, `ke_hoach_cs` và phiên chụp.
- Event không có ID trong CSV dùng `BIGINT GENERATED ALWAYS AS IDENTITY`: chẩn đoán, đơn thuốc, xét nghiệm, thủ thuật, dị ứng, tiêm chủng, thiết bị cấy và vật tư.
- Các code chỉ unique trong code system: `UNIQUE (ma_hethong_id, gia_tri_ma)`.
- Không dùng tên, description, `CHARGEID` hoặc timestamp làm primary key.
- Bảng chuẩn hóa phải có `hash_nguon` hoặc metadata lineage ở staging để có thể truy ngược về raw.

### 3.3. Kiểu dữ liệu

- UUID: `uuid` và phải reject giá trị rỗng/`0` trước khi cast.
- Date: `date`; timestamp: `timestamptz`, quy đổi UTC.
- Tiền USD: `numeric(18,2)`; không dùng floating point.
- Count/units: `integer` hoặc `bigint` tùy quy mô.
- Empty string ở raw chuyển thành NULL trong staging.
- Không lưu tuổi cố định trong bảng bệnh nhân. Tuổi là thuộc tính phụ thuộc ngày tham chiếu, tính trong view.

## 4. Danh Mục Và Master Data

### 4.1. Code system và concept

#### `stg.dm_hethong_ma`

Một dòng cho mỗi hệ thống mã: SNOMED CT, LOINC, RxNorm, CVX, ICD-10-CM, HCPCS/CPT, DICOM và `Unknown`.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `ma_hethong` | SMALLINT PK | Mã định danh hệ thống |
| `ma_hethong_ky_hieu` | VARCHAR(30) UNIQUE NOT NULL | Ký hiệu viết tắt (SNOMED, LOINC...) |
| `ten_hethong` | VARCHAR(200) NOT NULL | Tên đầy đủ hệ thống mã |
| `nhan_phien_ban` | VARCHAR(50) | Phiên bản |
| `la_ben_ngoai` | BOOLEAN | Có phải hệ thống mã bên ngoài |
| `ten_nguon` | VARCHAR(50) | Nguồn dữ liệu |

#### `stg.dm_khai_niem`

Một dòng cho một mã trong một code system.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `kn_id` | BIGINT PK | Khóa chính khái niệm |
| `ma_hethong_id` | SMALLINT FK → dm_hethong_ma | Hệ thống mã |
| `gia_tri_ma` | VARCHAR(100) NOT NULL | Giá trị mã (vd: 10509002) |
| `ten_chuan` | VARCHAR(500) | Tên chuẩn hóa |
| `la_hoat_dong` | BOOLEAN NOT NULL DEFAULT TRUE | Còn hiệu lực |
| `UNIQUE (ma_hethong_id, gia_tri_ma)` | | |

Description từ CSV được giữ làm `mo_ta_nguon` ở staging hoặc lineage table. Nếu description giữa các file khác nhau, không overwrite âm thầm canonical name; đưa vào quality report.

#### `stg.dm_phanloai_kn`

Một concept có thể được dùng ở nhiều ngữ cảnh. Bảng này ghi domain sử dụng, ví dụ `condition`, `procedure`, `medication_reason`, `observation`, `vaccine`, `allergen`, `imaging_body_site`, `claim_diagnosis` hoặc `billing_procedure`.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `kn_id` | BIGINT PK, FK | Khái niệm |
| `ma_mien` | VARCHAR(30) PK | Mã miền sử dụng |
| `lop_ngu_nghia` | VARCHAR(30) | `disorder`, `finding`, `social_history`, `symptom`, `procedure`, `drug`, `vaccine`, `unknown` |
| `nguon_phan_loai` | VARCHAR(30) | `source_description`, `curated`, `external_terminology` |
| `do_tin_cay_pl` | DECIMAL(3,2) | Độ tin cậy phân loại (0-1) |
| `ghi_chu_pl` | VARCHAR(500) | Ghi chú phân loại |

Điều này cho phép loại social finding khỏi metric disease burden mà vẫn không xóa dữ liệu.

### 4.2. Các master entity

#### `stg.dm_to_chuc`

Master cơ sở cung cấp dịch vụ. UUID raw là PK. `doanh_thu_bao_cao` và `so_luot_phuc_vu` là số liệu snapshot của Synthea, không phải fact doanh thu hoặc utilization được tính từ event.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `to_chuc_id` | UUID PK | Khóa chính tổ chức |
| `ten_to_chuc` | VARCHAR(300) | Tên tổ chức |
| `thanh_pho` | VARCHAR(100) | Thành phố |
| `bang` | VARCHAR(50) | Bang |
| `ma_buu_dien` | VARCHAR(20) | Mã bưu điện |
| `vi_do` | DECIMAL(10,7) | Vĩ độ |
| `kinh_do` | DECIMAL(10,7) | Kinh độ |
| `so_dien_thoai` | VARCHAR(20) | Số điện thoại |
| `doanh_thu_bao_cao` | NUMERIC(18,2) | Doanh thu báo cáo (Synthea) |
| `so_luot_phuc_vu` | INTEGER | Số lượt phục vụ (Synthea) |

#### `stg.dm_nhan_vien`

Master nhân sự cung cấp dịch vụ, FK đến tổ chức. `ma_chuyen_khoa` là giá trị source; có thể chuẩn hóa thêm qua `stg.dm_chuyen_khoa` nhưng không được giả định rằng các specialty là mã chuẩn quốc tế.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `nhan_vien_id` | UUID PK | Khóa chính nhân viên |
| `to_chuc_id` | UUID FK → dm_to_chuc | Tổ chức trực thuộc |
| `ten_nhan_vien` | VARCHAR(200) | Tên nhân viên |
| `ma_gioi_tinh` | VARCHAR(10) | Mã giới tính |
| `ma_chuyen_khoa` | VARCHAR(100) | Mã chuyên khoa |
| `so_luot_phuc_vu` | INTEGER | Số lượt phục vụ (Synthea) |

#### `stg.dm_bao_hiem`

Master payer, với `ma_loai_bh` gồm tối thiểu `government`, `commercial`, `none`, `unknown`. Các cột `*_bao_cao` là aggregate do Synthea phát hành và phải được tách khỏi các measure tính từ claim/transaction.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `bh_id` | UUID PK | Khóa chính bảo hiểm |
| `ten_bao_hiem` | VARCHAR(200) | Tên đơn vị bảo hiểm |
| `ma_loai_bh` | VARCHAR(20) | Loại bảo hiểm (government/commercial/none) |
| `bang_tru_so` | VARCHAR(50) | Bang đặt trụ sở |
| `tien_chi_tra_bao_cao` | NUMERIC(18,2) | Tổng tiền chi trả (Synthea báo cáo) |
| `doanh_thu_bao_cao` | NUMERIC(18,2) | Doanh thu báo cáo |
| `so_kh_duy_nhat` | INTEGER | Số khách hàng duy nhất |
| `so_thang_thanh_vien` | INTEGER | Số tháng-thành-viên |

#### Các lookup domain

Nên tạo bảng lookup riêng, có PK là code và description, cho các giá trị có kiểm soát: loại khám (encounter class), nhóm xét nghiệm (observation category), kiểu giá trị (value type), đơn vị, giới tính, dân tộc, chủng tộc nguồn, loại bảo hiểm, vai trò bảo hiểm, trạng thái claim, loại claim, loại giao dịch, phương thức thanh toán, quyền sở hữu, loại dị ứng, nhóm dị ứng, mức độ nghiêm trọng và khoa/phòng.

Không chuẩn hóa mù `RACE=M/S` hoặc `MARITAL` thành giá trị y tế chuẩn. Giữ source code/raw value và đánh dấu `la_chuan_hoa = false` nếu chưa có mapping được xác nhận.

## 5. Bảng Nghiệp Vụ Nền Tảng

### 5.1. `stg.nt_benh_nhan`

**Grain:** một dòng cho một bệnh nhân Synthea.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `benh_nhan_id` | UUID PK | Khóa chính bệnh nhân |
| `ngay_sinh` | DATE | Ngày sinh |
| `ngay_tu_vong` | DATE | Ngày tử vong (NULL = chưa ghi nhận) |
| `ho` | VARCHAR(100) | Họ |
| `ten` | VARCHAR(100) | Tên |
| `ma_gioi_tinh` | VARCHAR(10) | Mã giới tính (F/M) |
| `ma_chung_toc_nguon` | VARCHAR(20) | Mã chủng tộc nguồn |
| `ma_dan_toc` | VARCHAR(20) | Mã dân tộc |
| `tinh_trang_hon_nhan` | VARCHAR(50) | Tình trạng hôn nhân (raw) |
| `noi_sinh` | VARCHAR(200) | Nơi sinh |
| `dia_chi` | VARCHAR(300) | Địa chỉ |
| `thanh_pho` | VARCHAR(100) | Thành phố |
| `bang` | VARCHAR(50) | Bang |
| `quan_huyen` | VARCHAR(100) | Quận/huyện |
| `ma_buu_dien` | VARCHAR(20) | Mã bưu điện |
| `vi_do` | DECIMAL(10,7) | Vĩ độ |
| `kinh_do` | DECIMAL(10,7) | Kinh độ |
| `tong_chi_phi_yte` | NUMERIC(18,2) | Tổng chi phí y tế (Synthea báo cáo) |
| `tong_tien_bh_chi_tra` | NUMERIC(18,2) | Tổng bảo hiểm chi trả (Synthea báo cáo) |

`ngay_tu_vong IS NULL` là trạng thái chưa có tử vong trong dataset, không nên diễn giải mạnh hơn là bệnh nhân chắc chắn còn sống ngoài phạm vi mô phỏng.

### 5.2. `stg.nt_luot_kham`

**Grain:** một dòng cho một lần tương tác bệnh nhân-hệ thống y tế, khóa là raw `encounters.Id`.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `luot_kham_id` | UUID PK | Khóa chính lượt khám |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `to_chuc_id` | UUID FK → dm_to_chuc | Cơ sở y tế |
| `nhan_vien_id` | UUID FK → dm_nhan_vien | Nhân viên phụ trách |
| `bh_id` | UUID FK → dm_bao_hiem | Đơn vị bảo hiểm |
| `ma_loai_kham` | VARCHAR(20) | Loại khám (wellness, ambulatory...) |
| `kn_kham_id` | BIGINT FK → dm_khai_niem | Khái niệm mã encounter |
| `thoi_diem_bat_dau` | TIMESTAMPTZ | Thời điểm bắt đầu |
| `thoi_diem_ket_thuc` | TIMESTAMPTZ | Thời điểm kết thúc |
| `chi_phi_co_ban` | NUMERIC(18,2) | Chi phí cơ bản |
| `tong_chi_phi_claim` | NUMERIC(18,2) | Tổng chi phí claim |
| `tien_bh_chi_tra` | NUMERIC(18,2) | Tiền bảo hiểm chi trả |
| `kn_ly_do_id` | BIGINT FK → dm_khai_niem | Khái niệm mã lý do khám |
| `mo_ta_ly_do` | VARCHAR(500) | Mô tả lý do khám (raw) |

Các giá trị nên tính ở view, không lưu lặp trong base table:

- `thoi_gian_kham_phut = thoi_diem_ket_thuc - thoi_diem_bat_dau`.
- `tien_tu_tra = tong_chi_phi_claim - tien_bh_chi_tra`.
- `ty_le_bao_phu = tien_bh_chi_tra / NULLIF(tong_chi_phi_claim, 0)`.

Ràng buộc:

- `thoi_diem_bat_dau <= thoi_diem_ket_thuc` khi cả hai khác NULL.
- `tong_chi_phi_claim >= 0`, `tien_bh_chi_tra >= 0`.
- `tien_bh_chi_tra <= tong_chi_phi_claim` cần báo quality exception thay vì luôn reject.

## 6. Bảng Nghiệp Vụ Lâm Sàng

### 6.1. `stg.ls_chan_doan`

**Grain:** một dòng raw condition event. Bảng dùng identity key vì CSV không có Id.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `cd_id` | BIGINT PK (IDENTITY) | Khóa chính chẩn đoán |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_chan_doan_id` | BIGINT FK → dm_khai_niem | Khái niệm mã chẩn đoán |
| `ngay_bat_dau` | DATE | Ngày bắt đầu mắc |
| `ngay_ket_thuc` | DATE | Ngày kết thúc (NULL = đang active) |
| `hash_nguon` | VARCHAR(64) | Hash dòng nguồn để lineage |

Trạng thái `la_hoat_dong/resolved`, duration và `la_man_tinh` là derived attributes:

- Active khi `ngay_ket_thuc IS NULL`.
- Mạn tính khi duration > 365 ngày; với active condition phải quy định `ngay_tham_chieu` trong metric.
- Disease metrics mặc định lọc `dm_phanloai_kn.lop_ngu_nghia = 'disorder'`; social findings vẫn được truy vấn riêng.

### 6.2. `stg.ls_don_thuoc`

**Grain:** một dòng kê thuốc trong raw.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `dt_id` | BIGINT PK (IDENTITY) | Khóa chính đơn thuốc |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `bh_id` | UUID FK → dm_bao_hiem | Bảo hiểm chi trả |
| `kn_thuoc_id` | BIGINT FK → dm_khai_niem | Khái niệm mã thuốc (RxNorm) |
| `thoi_diem_bat_dau` | TIMESTAMPTZ | Thời điểm bắt đầu dùng |
| `thoi_diem_ket_thuc` | TIMESTAMPTZ | Thời điểm ngừng |
| `chi_phi_co_ban` | NUMERIC(18,2) | Chi phí đơn vị |
| `tien_bh_chi_tra` | NUMERIC(18,2) | Bảo hiểm chi trả |
| `so_lan_cap` | INTEGER | Số lần cấp phát |
| `tong_chi_phi` | NUMERIC(18,2) | Tổng chi phí |
| `kn_ly_do_id` | BIGINT FK → dm_khai_niem | Khái niệm lý do kê đơn |
| `hash_nguon` | VARCHAR(64) | Hash dòng nguồn |

`tong_chi_phi` là số liệu nguồn; kiểm tra gần đúng `chi_phi_co_ban * so_lan_cap` nhưng không tự overwrite.

### 6.3. `stg.ls_xet_nghiem`

**Grain:** một lần quan sát tại một thời điểm.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `xn_id` | BIGINT PK (IDENTITY) | Khóa chính xét nghiệm |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham (nullable) | Lượt khám (~6% NULL) |
| `kn_xn_id` | BIGINT FK → dm_khai_niem | Khái niệm mã LOINC |
| `thoi_diem_do` | TIMESTAMPTZ | Thời điểm đo |
| `ma_nhom_xn` | VARCHAR(30) | Nhóm (laboratory, vital-signs, survey...) |
| `ma_kieu_gia_tri` | VARCHAR(10) | Kiểu giá trị (numeric/text) |
| `gia_tri_so` | NUMERIC(30,10) | Giá trị số (khi TYPE=numeric) |
| `gia_tri_chu` | VARCHAR(500) | Giá trị text (khi TYPE=text) |
| `ma_don_vi` | VARCHAR(20) | Mã đơn vị đo |
| `gia_tri_nguon` | VARCHAR(500) | Giá trị gốc từ CSV |

Blood pressure dạng systolic/diastolic numeric và dạng composite text không được gộp tự động nếu chưa có quy tắc parse riêng.

### 6.4. `stg.ls_thu_thuat`

**Grain:** một lần thực hiện procedure. Giữ SNOMED concept, thời gian, cost, encounter và reason concept.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `tt_id` | BIGINT PK (IDENTITY) | Khóa chính thủ thuật |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_thu_thuat_id` | BIGINT FK → dm_khai_niem | Khái niệm mã thủ thuật |
| `thoi_diem_bat_dau` | TIMESTAMPTZ | Thời điểm bắt đầu |
| `thoi_diem_ket_thuc` | TIMESTAMPTZ | Thời điểm kết thúc |
| `chi_phi_co_ban` | NUMERIC(18,2) | Chi phí thủ thuật |
| `kn_ly_do_id` | BIGINT FK → dm_khai_niem | Khái niệm lý do |
| `hash_nguon` | VARCHAR(64) | Hash dòng nguồn |

Không suy diễn procedure là phẫu thuật; phân tích hiện tại cho thấy phần lớn là screening, assessment và counseling.

### 6.5. Dị ứng, kế hoạch chăm sóc, tiêm chủng, thiết bị cấy, vật tư

#### `stg.ls_di_ung`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `du_id` | BIGINT PK (IDENTITY) | Khóa chính dị ứng |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám phát hiện |
| `kn_di_ung_id` | BIGINT FK → dm_khai_niem | Khái niệm tác nhân dị ứng |
| `ngay_ghi_nhan` | DATE | Ngày ghi nhận |
| `ma_loai_du` | VARCHAR(20) | Loại (allergy/intolerance) |
| `ma_nhom_du` | VARCHAR(20) | Nhóm (environment/food/medication) |
| `hash_nguon` | VARCHAR(64) | Hash dòng nguồn |

#### `stg.ls_phan_ung`

Reaction 1 và reaction 2 được tách thành bảng riêng.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `pu_id` | BIGINT PK (IDENTITY) | Khóa chính phản ứng |
| `du_id` | BIGINT FK → ls_di_ung | Dị ứng liên quan |
| `ten_phan_ung` | VARCHAR(200) | Tên phản ứng |
| `mo_ta_phan_ung` | VARCHAR(500) | Mô tả phản ứng |
| `ma_nghiem_trong` | VARCHAR(20) | Mức độ (MILD/MODERATE/SEVERE) |

#### `stg.ls_ke_hoach_cs`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `khcs_id` | UUID PK | Khóa chính kế hoạch chăm sóc |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_ke_hoach_id` | BIGINT FK → dm_khai_niem | Khái niệm mã kế hoạch |
| `ngay_bat_dau` | DATE | Ngày bắt đầu |
| `ngay_ket_thuc` | DATE | Ngày kết thúc (nullable) |
| `kn_ly_do_id` | BIGINT FK → dm_khai_niem | Khái niệm lý do |

#### `stg.ls_tiem_chung`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `tc_id` | BIGINT PK (IDENTITY) | Khóa chính tiêm chủng |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_vaccine_id` | BIGINT FK → dm_khai_niem | Khái niệm mã vaccine (CVX) |
| `thoi_diem_tiem` | TIMESTAMPTZ | Thời điểm tiêm |
| `chi_phi_co_ban` | NUMERIC(18,2) | Chi phí |

#### `stg.ls_thiet_bi_cay`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `tbc_id` | BIGINT PK (IDENTITY) | Khóa chính thiết bị cấy |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_tb_id` | BIGINT FK → dm_khai_niem | Khái niệm mã thiết bị |
| `thoi_diem_cay` | TIMESTAMPTZ | Thời điểm cấy ghép |
| `thoi_diem_go` | TIMESTAMPTZ | Thời điểm tháo/gỡ (nullable) |
| `ma_udi` | VARCHAR(200) | Mã UDI (FDA) |

#### `stg.ls_vat_tu`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `vt_id` | BIGINT PK (IDENTITY) | Khóa chính vật tư |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `kn_vt_id` | BIGINT FK → dm_khai_niem | Khái niệm mã vật tư |
| `ngay_su_dung` | DATE | Ngày sử dụng |
| `so_luong` | INTEGER | Số lượng (phải >= 0) |

Các bảng này đều có patient FK và encounter FK nullable/required theo quality profiling. Không tạo FK bắt buộc cho các dòng mà raw thực tế có thể thiếu encounter.

## 7. Bảo Hiểm Và Coverage

### 7.1. `stg.bh_giai_doan`

**Grain:** một giai đoạn coverage của một patient, tương ứng một dòng `payer_transitions`.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `gd_id` | BIGINT PK (IDENTITY) | Khóa chính giai đoạn |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `ma_thanh_vien` | UUID (nullable) | Mã thành viên bảo hiểm |
| `thoi_diem_bat_dau` | TIMESTAMPTZ | Thời điểm bắt đầu |
| `thoi_diem_ket_thuc` | TIMESTAMPTZ | Thời điểm kết thúc |
| `ma_so_huu` | VARCHAR(20) | Quyền sở hữu (Self/Guardian/Spouse) |
| `ten_chu_so_huu` | VARCHAR(200) | Tên chủ sở hữu |

Không gộp các khoảng thời gian liền kề nếu chưa có quy tắc nghiệp vụ; mỗi raw row là một record lịch sử cần bảo toàn.

### 7.2. `stg.bh_don_vi_chi_tra`

Chuẩn hóa primary/secondary payer:

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `gd_id` | BIGINT PK, FK → bh_giai_doan | Giai đoạn bảo hiểm |
| `ma_vai_tro_bh` | VARCHAR(10) PK | Vai trò (primary/secondary) |
| `bh_id` | UUID FK → dm_bao_hiem | Đơn vị bảo hiểm |

Secondary payer vắng mặt thì không tạo row. Validation cần kiểm tra overlap coverage theo bệnh nhân, nhưng không cấm overlap ngay vì dual coverage là hợp lệ.

## 8. Thanh Toán Và Claim

### 8.1. `stg.tt_yeu_cau`

**Grain:** một claim raw, khóa `claims.Id`.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `yeu_cau_id` | UUID PK | Khóa chính yêu cầu thanh toán |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám (qua appointment_id) |
| `nv_gui_id` | UUID FK → dm_nhan_vien | Provider gửi claim |
| `nv_giam_sat_id` | UUID FK → dm_nhan_vien | Provider giám sát |
| `nv_gioi_thieu_id` | UUID FK → dm_nhan_vien (nullable) | Provider giới thiệu (luôn NULL) |
| `khoa_id` | INTEGER FK → dm_khoa | Khoa/phòng |
| `khoa_bn_id` | INTEGER | Khoa từ góc nhìn bệnh nhân |
| `thoi_diem_benh_hien_tai` | TIMESTAMPTZ | Ngày khởi phát bệnh hiện tại |
| `thoi_diem_phuc_vu` | TIMESTAMPTZ | Ngày thực hiện dịch vụ |

Claim có thể gắn với encounter qua `luot_kham_id`, nhưng quan hệ là nhiều claim cho một encounter.

### 8.2. `stg.tt_trach_nhiem`

**Grain:** một trách nhiệm thanh toán của một claim theo vai trò.

Mapping từ raw:

| Raw | `ma_vai_tro_tn` |
|---|---|
| `PRIMARYPATIENTINSURANCEID`, `STATUS1`, `OUTSTANDING1`, `LASTBILLEDDATE1`, `HEALTHCARECLAIMTYPEID1` | `primary` |
| `SECONDARYPATIENTINSURANCEID`, `STATUS2`, `OUTSTANDING2`, `LASTBILLEDDATE2`, `HEALTHCARECLAIMTYPEID2` | `secondary` |
| `STATUSP`, `OUTSTANDINGP`, `LASTBILLEDDATEP` | `patient` |

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `yeu_cau_id` | UUID PK, FK → tt_yeu_cau | Yêu cầu thanh toán |
| `ma_vai_tro_tn` | VARCHAR(10) PK | Vai trò (primary/secondary/patient) |
| `bh_id` | UUID FK → dm_bao_hiem (nullable) | Đơn vị bảo hiểm |
| `bh_bn_id` | UUID | ID bảo hiểm của bệnh nhân |
| `loai_claim_id` | INTEGER FK → dm_loai_claim | Loại claim |
| `ma_trang_thai` | VARCHAR(20) | Trạng thái (CLOSED/BILLED) |
| `tien_con_no` | NUMERIC(18,2) | Số tiền còn nợ |
| `thoi_diem_gui_cuoi` | TIMESTAMPTZ | Ngày gửi bill cuối cùng |

Giá trị payer raw là `0` được chuyển thành NULL payer, không tạo một payer giả có UUID `0`.

### 8.3. `stg.tt_chan_doan`

**Grain:** một diagnosis position trong claim, sequence 1 đến 8.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `yeu_cau_id` | UUID PK, FK → tt_yeu_cau | Yêu cầu thanh toán |
| `thu_tu_cd` | SMALLINT PK | Thứ tự chẩn đoán (1..8) |
| `kn_chan_doan_id` | BIGINT FK → dm_khai_niem | Khái niệm mã chẩn đoán |
| `ma_cd_nguon` | VARCHAR(100) | Mã chẩn đoán gốc |

Chỉ gán `kn_chan_doan_id` khi xác định được code system; không tự coi mọi claim code là SNOMED hoặc ICD-10-CM.

### 8.4. `stg.tt_giao_dich`

**Grain:** một dòng trong `claims_transactions.csv`, bất kể type.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `gdich_id` | UUID PK | Khóa chính giao dịch |
| `yeu_cau_id` | UUID FK → tt_yeu_cau | Claim cha |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `so_dong_tinh_phi` | INTEGER | ID dòng charge |
| `ma_loai_gdich` | VARCHAR(20) | Loại (CHARGE/PAYMENT/TRANSFEROUT/TRANSFERIN) |
| `so_tien` | NUMERIC(18,2) | Số tiền |
| `ma_pt_thanh_toan` | VARCHAR(20) | Phương thức thanh toán |
| `thoi_diem_tu` | TIMESTAMPTZ | Từ ngày |
| `thoi_diem_den` | TIMESTAMPTZ | Đến ngày |
| `noi_dv_id` | UUID FK → dm_to_chuc | Nơi thực hiện dịch vụ |
| `kn_thu_thuat_id` | BIGINT FK → dm_khai_niem | Mã thủ thuật được tính phí |
| `so_don_vi` | INTEGER | Số đơn vị |
| `don_gia` | NUMERIC(18,2) | Đơn giá |
| `gdich_chuyen_di_id` | UUID FK → tt_giao_dich (nullable) | Giao dịch transfer gốc |
| `tien_thanh_toan` | NUMERIC(18,2) | Tiền thanh toán |
| `tien_dieu_chinh` | NUMERIC(18,2) | Tiền điều chỉnh |
| `tien_chuyen` | NUMERIC(18,2) | Tiền chuyển |
| `tien_con_no` | NUMERIC(18,2) | Tiền còn nợ |
| `nhan_vien_id` | UUID FK → dm_nhan_vien | Provider thực hiện |
| `nv_giam_sat_id` | UUID FK → dm_nhan_vien | Provider giám sát |

`tien_dieu_chinh` có thể NULL trong raw và không được tự đổi thành 0 nếu cần phân biệt missing với zero. `gdich_chuyen_di_id` là self-FK nullable, chỉ populate khi UUID match một transaction cùng claim.

### 8.5. `stg.tt_gdich_chan_doan`

**Grain:** một tham chiếu diagnosis của một transaction.

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `gdich_id` | UUID PK, FK → tt_giao_dich | Giao dịch |
| `vi_tri_tham_chieu` | SMALLINT PK | Vị trí tham chiếu (1..4) |
| `yeu_cau_id` | UUID FK | Claim cha |
| `thu_tu_cd` | SMALLINT FK → tt_chan_doan | Thứ tự chẩn đoán (1..8) |

Dùng composite FK `(yeu_cau_id, thu_tu_cd)` để không liên kết nhầm chẩn đoán của claim khác.

## 9. Chẩn Đoán Hình Ảnh: Tách Phiên Chụp Và Ảnh

Raw imaging có 920 `Id` study nhưng 151,638 instance. Vì vậy:

#### `stg.ha_phien_chup`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `phien_chup_id` | UUID PK | Khóa chính phiên chụp |
| `benh_nhan_id` | UUID FK → nt_benh_nhan | Bệnh nhân |
| `luot_kham_id` | UUID FK → nt_luot_kham | Lượt khám |
| `thoi_diem_thuc_hien` | TIMESTAMPTZ | Thời điểm chụp |
| `ma_uid_series` | VARCHAR(200) | DICOM Series UID |
| `kn_vi_tri_id` | BIGINT FK → dm_khai_niem | Khái niệm vị trí giải phẫu |
| `ma_phuong_thuc` | VARCHAR(10) | Phương thức chụp (CT/US/DX/CR) |
| `kn_thu_thuat_id` | BIGINT FK → dm_khai_niem | Khái niệm mã thủ thuật |

#### `stg.ha_anh`

| Cột | Kiểu | Ý nghĩa |
|-----|------|---------|
| `anh_id` | BIGINT PK (IDENTITY) | Khóa chính ảnh |
| `phien_chup_id` | UUID FK → ha_phien_chup | Phiên chụp |
| `ma_uid_anh` | VARCHAR(200) | DICOM Instance UID |
| `kn_sop_id` | BIGINT FK → dm_khai_niem | Khái niệm SOP Class |

Không đặt primary key trên toàn bộ raw row bằng `Id`. Trước khi tạo unique constraint trên `ma_uid_series` hoặc `ma_uid_anh`, phải chạy duplicate check.

## 10. Mapping Từ Raw Sang Mô Hình Đích

| Raw CSV | Mô hình đích | Quy tắc |
|---|---|---|
| `patients` | `stg.nt_benh_nhan` | Cast date/decimal/UUID; giữ raw race, marital; đổi empty thành NULL. |
| `encounters` | `stg.nt_luot_kham` | Map tổ chức/nhân viên/bảo hiểm; code/reason qua khái niệm; tính metrics ở view. |
| `conditions` | `stg.ls_chan_doan` | Tạo identity key; map concept và semantic class; không loại social finding. |
| `medications` | `stg.ls_don_thuoc` | RxNorm concept; giữ total cost nguồn và kiểm tra công thức. |
| `observations` | `stg.ls_xet_nghiem` | Parse theo TYPE; encounter nullable; numeric/text tách cột. |
| `procedures` | `stg.ls_thu_thuat` | SNOMED concept; reason nullable. |
| `claims` | `stg.tt_yeu_cau`, `stg.tt_trach_nhiem`, `stg.tt_chan_doan` | Unpivot payer responsibility và diagnosis positions. |
| `claims_transactions` | `stg.tt_giao_dich`, `stg.tt_gdich_chan_doan` | Giữ raw transaction grain; unpivot diagnosis references; map transfer self-FK nếu hợp lệ. |
| `organizations` | `stg.dm_to_chuc` | Master UUID; reported aggregate giữ tên rõ ràng. |
| `providers` | `stg.dm_nhan_vien` | FK tổ chức; specialty source code. |
| `payers` | `stg.dm_bao_hiem` | Payer type curated; reported aggregates không trộn vào fact. |
| `payer_transitions` | `stg.bh_giai_doan`, `stg.bh_don_vi_chi_tra` | Tách primary/secondary payer. |
| `allergies` | `stg.ls_di_ung`, `stg.ls_phan_ung` | Unpivot reaction 1/2; system Unknown giữ nguyên. |
| `careplans` | `stg.ls_ke_hoach_cs` | Giữ raw plan/reason concept. |
| `immunizations` | `stg.ls_tiem_chung` | Tạo identity key; CVX concept. |
| `devices` | `stg.ls_thiet_bi_cay` | Giữ UDI; stop nullable = thiết bị đang hiện diện. |
| `imaging_studies` | `stg.ha_phien_chup`, `stg.ha_anh` | Group theo raw Id/series; một raw row thành một ảnh. |
| `supplies` | `stg.ls_vat_tu` | Tạo identity key; quantity integer không âm. |

## 11. Data Quality Contract

### 11.1. Integrity bắt buộc

1. Không NULL hoặc duplicate ở các natural PK UUID.
2. Mọi FK bệnh nhân, lượt khám, nhân viên, tổ chức, bảo hiểm hợp lệ, ngoại trừ sentinel `0` đã chuyển NULL.
3. `thoi_diem_bat_dau <= thoi_diem_ket_thuc`, `ngay_sinh <= ngay_tu_vong` khi có ngày tử vong.
4. Không âm ở chi phí, tiền bảo hiểm, số tiền và số lượng, trừ điều chỉnh/chuyển tiền theo quy ước giao dịch.
5. `thoi_diem_do` parse được; numeric observation chỉ cast khi `ma_kieu_gia_tri = numeric`.
6. Mỗi transaction diagnosis reference trỏ đến diagnosis position cùng claim.
7. Mỗi imaging instance trỏ đến một phiên chụp tồn tại.

### 11.2. Kiểm tra reconciliation

- Row count raw so với staging và target theo từng bảng.
- `nt_luot_kham.tong_chi_phi_claim` không được cộng cùng `tt_giao_dich` trong cùng metric nếu chưa xác định chúng là hai lớp chi phí khác nhau.
- `ls_don_thuoc.tong_chi_phi` đối chiếu với `chi_phi_co_ban * so_lan_cap` trong tolerance được công bố.
- `dm_bao_hiem.*` chỉ dùng để đối chiếu snapshot; measure chính phải tính từ event/claim.
- Transfer out/in cân bằng theo transfer link và type.
- `tt_yeu_cau.benh_nhan_id = tt_giao_dich.yeu_cau.benh_nhan_id`; `tt_giao_dich.luot_kham_id = tt_yeu_cau.luot_kham_id` khi cả hai có giá trị.

### 11.3. Quy tắc diễn giải

- Coverage bằng 0 là zero quan sát được, không tự đổi thành NULL.
- Outstanding bằng 0 không chứng minh không có nợ trong thế giới thực.
- `la_hoat_dong` chỉ là chưa có ngày kết thúc trong dataset.
- Synthetic data không được dùng để suy luận prevalence hoặc hiệu quả điều trị ngoài phạm vi mô phỏng.

## 12. Index Và Hiệu Năng

Các index tối thiểu:

- `stg.nt_luot_kham(benh_nhan_id, thoi_diem_bat_dau)`, `(to_chuc_id, thoi_diem_bat_dau)`, `(ma_loai_kham, thoi_diem_bat_dau)`.
- Mọi clinical event `(benh_nhan_id, thoi_diem_bat_dau/thoi_diem_do)` và `(luot_kham_id)`.
- `stg.bh_giai_doan(benh_nhan_id, thoi_diem_bat_dau, thoi_diem_ket_thuc)`.
- `stg.tt_yeu_cau(benh_nhan_id, thoi_diem_phuc_vu)`, `(luot_kham_id)`, `(nv_gui_id)`.
- `stg.tt_trach_nhiem(bh_id, ma_trang_thai)`.
- `stg.tt_giao_dich(yeu_cau_id, ma_loai_gdich)`, `(luot_kham_id, thoi_diem_tu)`, `(nhan_vien_id)`.
- `stg.ha_phien_chup(benh_nhan_id, thoi_diem_thuc_hien)` và `stg.ha_anh(phien_chup_id)`.
- BRIN index cho các bảng lớn theo timestamp nếu dữ liệu được load gần thứ tự thời gian.

Không tạo index cho mọi cột raw hoặc mọi description; ưu tiên FK, filter, join và thời gian.

## 13. Lớp Reporting Và Cube

Mô hình normalized ở trên là source of truth cho business data. `product` nên cung cấp các view/materialized projection có grain rõ ràng:

- `product.dim_benh_nhan`: một dòng bệnh nhân.
- `product.dim_bao_hiem`: một dòng bảo hiểm.
- `product.dim_nhan_vien`: một dòng nhân viên.
- `product.dim_to_chuc`: một dòng tổ chức.
- `product.dim_chan_doan`: một dòng mã chẩn đoán.
- `product.dim_don_thuoc`: một dòng mã thuốc.
- `product.dim_thu_thuat`: một dòng mã thủ thuật.
- `product.dim_ngay`: một dòng ngày (surrogate key YYYYMMDD).
- `product.fact_luot_kham`: một dòng lượt khám.
- `product.fact_chan_doan`: một dòng sự kiện chẩn đoán.
- `product.fact_don_thuoc`: một dòng đơn thuốc.
- `product.fact_xet_nghiem`: một dòng xét nghiệm.
- `product.fact_thu_thuat`: một dòng thủ thuật.
- `product.fact_yeu_cau`: một dòng claim/trách nhiệm.
- `product.fact_giao_dich`: một dòng giao dịch.

Khi Cube join nhiều fact, phải dùng `count_distinct` theo business key và tránh cộng measure ở hai grain cùng lúc.

## 14. Lộ Trình Triển Khai

1. Bổ sung schema đích (`stg`, `product`) và catalog lookup; seed code systems/domain values.
2. Tạo staging typed cho 18 raw tables, bao gồm `hash_nguon` và reject/quarantine view.
3. Load master/danh mục: khái niệm, tổ chức, nhân viên, bảo hiểm, khoa/phòng.
4. Load `stg.nt_benh_nhan` và `stg.nt_luot_kham`; chạy FK/date/cost checks.
5. Load lâm sàng và bảo hiểm events.
6. Load thanh toán theo thứ tự: yêu cầu, trách nhiệm, chẩn đoán claim, giao dịch, giao dịch-chẩn đoán.
7. Tách hình ảnh phiên chụp/ảnh và kiểm tra uniqueness.
8. Tạo reporting views cho Cube, sau đó mới thêm surrogate keys hoặc pre-aggregation phục vụ hiệu năng.
9. Chạy quality gates và lưu kết quả theo load batch.

Thiết kế này ưu tiên tính đúng grain, khả năng giải thích và truy vết dữ liệu, đồng thời toàn bộ tên gọi dùng tiếng Việt để phục vụ khách hàng Việt Nam. Các bảng reporting/star schema có thể được xây thêm mà không làm mất mô hình quan hệ chuẩn hóa phía dưới.
