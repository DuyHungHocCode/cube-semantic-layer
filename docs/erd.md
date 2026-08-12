# Synthea Relational Core ERD (tiếng Việt)

Đây là ERD của mô hình quan hệ đích, không phải ERD của 18 bảng raw. Raw được giữ trong schema `source` để phục vụ lineage và reload. Toàn bộ 29 bảng thiết kế sống trong một schema duy nhất là `stg`, tổ chức theo nhóm prefix: `dm_` (danh mục), `nt_` (nền tảng), `ls_` (lâm sàng), `bh_` (bảo hiểm), `tt_` (thanh toán), `ha_` (hình ảnh). Tầng phân tích (`product`) sẽ chứa các bảng `dim_*` và `fact_*`. Toàn bộ tên bảng, tên cột dùng tiếng Việt (có thể viết tắt).

## Full Relational ERD

```mermaid
erDiagram
    DM_HETHONG_MA {
        smallint ma_hethong PK
        string ma_hethong_ky_hieu UK
        string ten_hethong
        string nhan_phien_ban
        boolean la_ben_ngoai
        string ten_nguon
    }

    DM_KHAI_NIEM {
        bigint kn_id PK
        smallint ma_hethong_id FK
        string gia_tri_ma
        string ten_chuan
        boolean la_hoat_dong
    }

    DM_PHANLOAI_KN {
        bigint kn_id PK,FK
        string ma_mien PK
        string lop_ngu_nghia
        string nguon_phan_loai
        decimal do_tin_cay_pl
        string ghi_chu_pl
    }

    DM_TO_CHUC {
        uuid to_chuc_id PK
        string ten_to_chuc
        string thanh_pho
        string bang
        string ma_buu_dien
        decimal vi_do
        decimal kinh_do
        string so_dien_thoai
        decimal doanh_thu_bao_cao
        int so_luot_phuc_vu
    }

    DM_NHAN_VIEN {
        uuid nhan_vien_id PK
        uuid to_chuc_id FK
        string ten_nhan_vien
        string ma_gioi_tinh
        string ma_chuyen_khoa
        int so_luot_phuc_vu
    }

    DM_BAO_HIEM {
        uuid bh_id PK
        string ten_bao_hiem
        string ma_loai_bh
        string bang_tru_so
        decimal tien_chi_tra_bao_cao
        decimal doanh_thu_bao_cao
        int so_kh_duy_nhat
        int so_thang_thanh_vien
    }

    DM_KHOA {
        int khoa_id PK
        string ten_khoa_nguon
    }

    DM_LOAI_CLAIM {
        int loai_claim_id PK
        string ten_loai_claim
    }

    NT_BENH_NHAN {
        uuid benh_nhan_id PK
        date ngay_sinh
        date ngay_tu_vong
        string ho
        string ten
        string ma_gioi_tinh
        string ma_chung_toc_nguon
        string ma_dan_toc
        string tinh_trang_hon_nhan
        string noi_sinh
        string dia_chi
        string thanh_pho
        string bang
        string quan_huyen
        string ma_buu_dien
        decimal vi_do
        decimal kinh_do
        decimal tong_chi_phi_yte
        decimal tong_tien_bh_chi_tra
    }

    NT_LUOT_KHAM {
        uuid luot_kham_id PK
        uuid benh_nhan_id FK
        uuid to_chuc_id FK
        uuid nhan_vien_id FK
        uuid bh_id FK
        string ma_loai_kham
        bigint kn_kham_id FK
        timestamptz thoi_diem_bat_dau
        timestamptz thoi_diem_ket_thuc
        decimal chi_phi_co_ban
        decimal tong_chi_phi_claim
        decimal tien_bh_chi_tra
        bigint kn_ly_do_id FK
        string mo_ta_ly_do
    }

    BH_GIAI_DOAN {
        bigint gd_id PK
        uuid benh_nhan_id FK
        uuid ma_thanh_vien
        timestamptz thoi_diem_bat_dau
        timestamptz thoi_diem_ket_thuc
        string ma_so_huu
        string ten_chu_so_huu
    }

    BH_DON_VI_CHI_TRA {
        bigint gd_id PK,FK
        string ma_vai_tro_bh PK
        uuid bh_id FK
    }

    LS_CHAN_DOAN {
        bigint cd_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_chan_doan_id FK
        date ngay_bat_dau
        date ngay_ket_thuc
        string hash_nguon
    }

    LS_DON_THUOC {
        bigint dt_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        uuid bh_id FK
        bigint kn_thuoc_id FK
        timestamptz thoi_diem_bat_dau
        timestamptz thoi_diem_ket_thuc
        decimal chi_phi_co_ban
        decimal tien_bh_chi_tra
        int so_lan_cap
        decimal tong_chi_phi
        bigint kn_ly_do_id FK
        string hash_nguon
    }

    LS_XET_NGHIEM {
        bigint xn_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_xn_id FK
        timestamptz thoi_diem_do
        string ma_nhom_xn
        string ma_kieu_gia_tri
        decimal gia_tri_so
        string gia_tri_chu
        string ma_don_vi
        string gia_tri_nguon
    }

    LS_THU_THUAT {
        bigint tt_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_thu_thuat_id FK
        timestamptz thoi_diem_bat_dau
        timestamptz thoi_diem_ket_thuc
        decimal chi_phi_co_ban
        bigint kn_ly_do_id FK
        string hash_nguon
    }

    LS_DI_UNG {
        bigint du_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_di_ung_id FK
        date ngay_ghi_nhan
        string ma_loai_du
        string ma_nhom_du
        string hash_nguon
    }

    LS_PHAN_UNG {
        bigint pu_id PK
        bigint du_id FK
        string ten_phan_ung
        string mo_ta_phan_ung
        string ma_nghiem_trong
    }

    LS_KE_HOACH_CS {
        uuid khcs_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_ke_hoach_id FK
        date ngay_bat_dau
        date ngay_ket_thuc
        bigint kn_ly_do_id FK
    }

    LS_TIEM_CHUNG {
        bigint tc_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_vaccine_id FK
        timestamptz thoi_diem_tiem
        decimal chi_phi_co_ban
    }

    LS_THIET_BI_CAY {
        bigint tbc_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_tb_id FK
        timestamptz thoi_diem_cay
        timestamptz thoi_diem_go
        string ma_udi
    }

    LS_VAT_TU {
        bigint vt_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        bigint kn_vt_id FK
        date ngay_su_dung
        int so_luong
    }

    HA_PHIEN_CHUP {
        uuid phien_chup_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        timestamptz thoi_diem_thuc_hien
        string ma_uid_series
        bigint kn_vi_tri_id FK
        string ma_phuong_thuc
        bigint kn_thu_thuat_id FK
    }

    HA_ANH {
        bigint anh_id PK
        uuid phien_chup_id FK
        string ma_uid_anh
        bigint kn_sop_id FK
    }

    TT_YEU_CAU {
        uuid yeu_cau_id PK
        uuid benh_nhan_id FK
        uuid luot_kham_id FK
        uuid nv_gui_id FK
        uuid nv_giam_sat_id FK
        uuid nv_gioi_thieu_id FK
        int khoa_id FK
        int khoa_bn_id
        timestamptz thoi_diem_benh_hien_tai
        timestamptz thoi_diem_phuc_vu
    }

    TT_TRACH_NHIEM {
        uuid yeu_cau_id PK,FK
        string ma_vai_tro_tn PK
        uuid bh_id FK
        uuid bh_bn_id
        int loai_claim_id FK
        string ma_trang_thai
        decimal tien_con_no
        timestamptz thoi_diem_gui_cuoi
    }

    TT_CHAN_DOAN {
        uuid yeu_cau_id PK,FK
        smallint thu_tu_cd PK
        bigint kn_chan_doan_id FK
        string ma_cd_nguon
    }

    TT_GIAO_DICH {
        uuid gdich_id PK
        uuid yeu_cau_id FK
        uuid luot_kham_id FK
        int so_dong_tinh_phi
        string ma_loai_gdich
        decimal so_tien
        string ma_pt_thanh_toan
        timestamptz thoi_diem_tu
        timestamptz thoi_diem_den
        uuid noi_dv_id FK
        bigint kn_thu_thuat_id FK
        int so_don_vi
        decimal don_gia
        uuid gdich_chuyen_di_id FK
        decimal tien_thanh_toan
        decimal tien_dieu_chinh
        decimal tien_chuyen
        decimal tien_con_no
        uuid nhan_vien_id FK
        uuid nv_giam_sat_id FK
    }

    TT_GDICH_CHAN_DOAN {
        uuid gdich_id PK,FK
        smallint vi_tri_tham_chieu PK
        uuid yeu_cau_id FK
        smallint thu_tu_cd FK
    }

    DM_HETHONG_MA ||--o{ DM_KHAI_NIEM : "định nghĩa"
    DM_KHAI_NIEM ||--o{ DM_PHANLOAI_KN : "phân loại thành"
    DM_TO_CHUC ||--o{ DM_NHAN_VIEN : "tuyển dụng"
    DM_TO_CHUC ||--o{ NT_LUOT_KHAM : "tổ chức khám"
    DM_TO_CHUC ||--o{ TT_GIAO_DICH : "nơi thực hiện DV"
    DM_NHAN_VIEN ||--o{ NT_LUOT_KHAM : "phụ trách khám"
    DM_NHAN_VIEN ||--o{ TT_YEU_CAU : "gửi claim"
    DM_NHAN_VIEN ||--o{ TT_GIAO_DICH : "thực hiện GD"
    DM_BAO_HIEM ||--o{ NT_LUOT_KHAM : "chi trả đợt khám"
    DM_BAO_HIEM ||--o{ LS_DON_THUOC : "chi trả thuốc"
    DM_BAO_HIEM ||--o{ BH_DON_VI_CHI_TRA : "đơn vị chi trả"
    DM_BAO_HIEM ||--o{ TT_TRACH_NHIEM : "chịu trách nhiệm"
    DM_KHOA ||--o{ TT_YEU_CAU : "khoa được phân"
    DM_LOAI_CLAIM ||--o{ TT_TRACH_NHIEM : "phân loại"

    NT_BENH_NHAN ||--o{ NT_LUOT_KHAM : "đi khám"
    NT_BENH_NHAN ||--o{ BH_GIAI_DOAN : "có giai đoạn BH"
    NT_BENH_NHAN ||--o{ LS_CHAN_DOAN : "được chẩn đoán"
    NT_BENH_NHAN ||--o{ LS_DON_THUOC : "được kê đơn"
    NT_BENH_NHAN ||--o{ LS_XET_NGHIEM : "được xét nghiệm"
    NT_BENH_NHAN ||--o{ LS_THU_THUAT : "được thực hiện"
    NT_BENH_NHAN ||--o{ LS_DI_UNG : "bị dị ứng"
    NT_BENH_NHAN ||--o{ LS_KE_HOACH_CS : "theo kế hoạch"
    NT_BENH_NHAN ||--o{ LS_TIEM_CHUNG : "được tiêm"
    NT_BENH_NHAN ||--o{ LS_THIET_BI_CAY : "được cấy ghép"
    NT_BENH_NHAN ||--o{ LS_VAT_TU : "sử dụng vật tư"
    NT_BENH_NHAN ||--o{ HA_PHIEN_CHUP : "được chụp"
    NT_BENH_NHAN ||--o{ TT_YEU_CAU : "có claim"

    NT_LUOT_KHAM ||--o{ LS_CHAN_DOAN : "ghi nhận chẩn đoán"
    NT_LUOT_KHAM ||--o{ LS_DON_THUOC : "kê đơn thuốc"
    NT_LUOT_KHAM ||--o{ LS_XET_NGHIEM : "thực hiện xét nghiệm"
    NT_LUOT_KHAM ||--o{ LS_THU_THUAT : "thực hiện thủ thuật"
    NT_LUOT_KHAM ||--o{ LS_DI_UNG : "phát hiện dị ứng"
    NT_LUOT_KHAM ||--o{ LS_KE_HOACH_CS : "lập kế hoạch"
    NT_LUOT_KHAM ||--o{ LS_TIEM_CHUNG : "thực hiện tiêm"
    NT_LUOT_KHAM ||--o{ LS_THIET_BI_CAY : "thực hiện cấy"
    NT_LUOT_KHAM ||--o{ LS_VAT_TU : "sử dụng vật tư"
    NT_LUOT_KHAM ||--o{ HA_PHIEN_CHUP : "thực hiện chụp"
    NT_LUOT_KHAM ||--o{ TT_YEU_CAU : "phát sinh claim"
    NT_LUOT_KHAM ||--o{ TT_GIAO_DICH : "được tính tiền"

    BH_GIAI_DOAN ||--|{ BH_DON_VI_CHI_TRA : "có bảo hiểm"
    LS_DI_UNG ||--o{ LS_PHAN_UNG : "gây phản ứng"
    HA_PHIEN_CHUP ||--|{ HA_ANH : "chứa ảnh"
    TT_YEU_CAU ||--|{ TT_TRACH_NHIEM : "phân bổ trách nhiệm"
    TT_YEU_CAU ||--o{ TT_CHAN_DOAN : "liệt kê chẩn đoán"
    TT_YEU_CAU ||--o{ TT_GIAO_DICH : "có giao dịch"
    TT_CHAN_DOAN ||--o{ TT_GDICH_CHAN_DOAN : "được tham chiếu bởi"
    TT_GIAO_DICH ||--o{ TT_GDICH_CHAN_DOAN : "tham chiếu chẩn đoán"
    TT_GIAO_DICH ||--o{ TT_GIAO_DICH : "chuyển tiền đến"

    DM_KHAI_NIEM ||--o{ NT_LUOT_KHAM : "kn_kham hoặc ly_do"
    DM_KHAI_NIEM ||--o{ LS_CHAN_DOAN : "chẩn đoán"
    DM_KHAI_NIEM ||--o{ LS_DON_THUOC : "thuốc hoặc lý do"
    DM_KHAI_NIEM ||--o{ LS_XET_NGHIEM : "xét nghiệm"
    DM_KHAI_NIEM ||--o{ LS_THU_THUAT : "thủ thuật hoặc lý do"
    DM_KHAI_NIEM ||--o{ LS_DI_UNG : "tác nhân dị ứng"
    DM_KHAI_NIEM ||--o{ LS_KE_HOACH_CS : "kế hoạch hoặc lý do"
    DM_KHAI_NIEM ||--o{ LS_TIEM_CHUNG : "vaccine"
    DM_KHAI_NIEM ||--o{ LS_THIET_BI_CAY : "thiết bị"
    DM_KHAI_NIEM ||--o{ LS_VAT_TU : "vật tư"
    DM_KHAI_NIEM ||--o{ HA_PHIEN_CHUP : "mã chẩn đoán HA"
    DM_KHAI_NIEM ||--o{ HA_ANH : "lớp SOP"
    DM_KHAI_NIEM ||--o{ TT_CHAN_DOAN : "chẩn đoán claim"
    DM_KHAI_NIEM ||--o{ TT_GIAO_DICH : "thủ thuật tính phí"
```

## Bảng Ánh Xạ Tên Cũ → Tên Mới (tiếng Việt)

| Tên cũ (English) | Schema cũ | Schema mới | Tên bảng mới (tiếng Việt) | Viết tắt |
|---|---|---|---|---|
| Code System | catalog | stg | dm_hethong_ma | Hệ thống mã |
| Concept | catalog | stg | dm_khai_niem | Khái niệm |
| Concept Domain | catalog | stg | dm_phanloai_kn | Phân loại khái niệm |
| Organization | catalog | stg | dm_to_chuc | Tổ chức |
| Provider | catalog | stg | dm_nhan_vien | Nhân viên |
| Payer | catalog | stg | dm_bao_hiem | Bảo hiểm |
| Department | catalog | stg | dm_khoa | Khoa/phòng |
| Claim Type | catalog | stg | dm_loai_claim | Loại claim |
| Patient | core | stg | nt_benh_nhan | Bệnh nhân |
| Encounter | core | stg | nt_luot_kham | Lượt khám |
| Condition Event | clinical | stg | ls_chan_doan | Chẩn đoán |
| Medication Order | clinical | stg | ls_don_thuoc | Đơn thuốc |
| Observation | clinical | stg | ls_xet_nghiem | Xét nghiệm |
| Procedure Event | clinical | stg | ls_thu_thuat | Thủ thuật |
| Allergy | clinical | stg | ls_di_ung | Dị ứng |
| Allergy Reaction | clinical | stg | ls_phan_ung | Phản ứng |
| Care Plan | clinical | stg | ls_ke_hoach_cs | Kế hoạch chăm sóc |
| Immunization | clinical | stg | ls_tiem_chung | Tiêm chủng |
| Device Implant | clinical | stg | ls_thiet_bi_cay | Thiết bị cấy ghép |
| Supply Usage | clinical | stg | ls_vat_tu | Vật tư |
| Coverage Period | insurance | stg | bh_giai_doan | Giai đoạn bảo hiểm |
| Coverage Payer | insurance | stg | bh_don_vi_chi_tra | Đơn vị chi trả |
| Claim | billing | stg | tt_yeu_cau | Yêu cầu thanh toán |
| Claim Responsibility | billing | stg | tt_trach_nhiem | Trách nhiệm |
| Claim Diagnosis | billing | stg | tt_chan_doan | Chẩn đoán claim |
| Transaction | billing | stg | tt_giao_dich | Giao dịch |
| Transaction Diagnosis | billing | stg | tt_gdich_chan_doan | Giao dịch - chẩn đoán |
| Imaging Study | imaging | stg | ha_phien_chup | Phiên chụp |
| Imaging Instance | imaging | stg | ha_anh | Ảnh |

## Ghi Chú Thiết Kế

- `DM_KHAI_NIEM` dùng khóa kép `(ma_hethong_id, gia_tri_ma)` để không nhầm cùng một chuỗi mã giữa SNOMED CT, LOINC, RxNorm, CVX, ICD-10-CM, HCPCS/CPT và DICOM.
- `TT_TRACH_NHIEM` thay thế các nhóm cột `STATUS1/2/P`, `OUTSTANDING1/2/P` và `LASTBILLEDDATE1/2/P` từ raw, mỗi dòng là một vai trò (primary/secondary/patient).
- `TT_CHAN_DOAN` thay thế `DIAGNOSIS1..8`; `TT_GDICH_CHAN_DOAN` thay thế `DIAGNOSISREF1..4`.
- `HA_PHIEN_CHUP` và `HA_ANH` xử lý đúng việc một `Id` study xuất hiện trên nhiều dòng ảnh trong raw.
- Các bảng event không có ID trong CSV dùng identity key (`BIGINT GENERATED ALWAYS AS IDENTITY`); không tự đặt unique key trên tổ hợp thời gian, bệnh nhân và mã vì raw có thể chứa các sự kiện trùng hợp lệ.
- Toàn bộ tên bảng, tên cột, comment dùng tiếng Việt có viết tắt để ngắn gọn, phục vụ đối tượng khách hàng Việt Nam.
- Tầng `source` (raw) giữ nguyên tên cột gốc từ CSV để bảo toàn lineage. Tầng `stg` (staging) đổi tên cột sang tiếng Việt snake_case và cast kiểu dữ liệu. Tầng `product` (mart) dùng star schema (`dim_*`, `fact_*`).

Chi tiết grain, quy tắc dữ liệu và mapping đầy đủ nằm trong [`relational_schema_design.md`](relational_schema_design.md).
