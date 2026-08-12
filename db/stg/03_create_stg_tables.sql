-- ============================================================
-- 03_create_stg_tables.sql
-- Synthea-Cube-Analytics — Create Staging Tables (29 tables)
-- ============================================================
-- Schema: stg
-- Convention:
--   Tên bảng:   tiếng Việt, prefix theo nhóm nghiệp vụ
--               dm_ = danh mục, nt_ = nền tảng, ls_ = lâm sàng
--               bh_ = bảo hiểm, tt_ = thanh toán, ha_ = hình ảnh
--   Tên cột:    tiếng Việt cho thuộc tính nghiệp vụ,
--               tiếng Anh cho khái niệm kỹ thuật/chuyên ngành
--   Comment:    tiếng Việt
--   Key:        UUID từ Synthea là natural key,
--               event không có ID dùng IDENTITY
--
-- Usage:
--   psql -U synthea -d synthea -f db/stg/03_create_stg_tables.sql
-- ============================================================

-- ============================================================
-- NHÓM 1: DANH MỤC (dm_) — Master & Reference Data
-- ============================================================

-- 1.1. Hệ thống mã y khoa (SNOMED CT, LOINC, RxNorm, CVX, ICD-10-CM...)
DROP TABLE IF EXISTS stg.dm_code_system CASCADE;
CREATE TABLE stg.dm_code_system (
    code_system_id   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    system_code      VARCHAR(30)  NOT NULL UNIQUE,
    ten_hethong      VARCHAR(200) NOT NULL,
    nhan_phien_ban   VARCHAR(50),
    la_ben_ngoai     BOOLEAN      NOT NULL DEFAULT TRUE,
    ten_nguon        VARCHAR(50)
);
COMMENT ON TABLE stg.dm_code_system IS 'Danh mục hệ thống mã y khoa: SNOMED CT, LOINC, RxNorm, CVX, ICD-10-CM, HCPCS, DICOM...';
COMMENT ON COLUMN stg.dm_code_system.code_system_id IS 'Mã định danh hệ thống (SMALLINT PK)';
COMMENT ON COLUMN stg.dm_code_system.system_code IS 'Ký hiệu viết tắt: SNOMED, LOINC, RxNorm, CVX, ICD10CM, HCPCS, DICOM';
COMMENT ON COLUMN stg.dm_code_system.ten_hethong IS 'Tên đầy đủ của hệ thống mã';
COMMENT ON COLUMN stg.dm_code_system.nhan_phien_ban IS 'Phiên bản (nếu có)';
COMMENT ON COLUMN stg.dm_code_system.la_ben_ngoai IS 'TRUE = hệ thống mã bên ngoài (SNOMED...), FALSE = mã nội bộ';

-- 1.2. Khái niệm y khoa (mỗi dòng = 1 mã trong 1 hệ thống)
DROP TABLE IF EXISTS stg.dm_concept CASCADE;
CREATE TABLE stg.dm_concept (
    concept_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code_system_id   SMALLINT     NOT NULL REFERENCES stg.dm_code_system(code_system_id),
    concept_code     VARCHAR(100) NOT NULL,
    ten_chuan        VARCHAR(500),
    la_hoat_dong     BOOLEAN      NOT NULL DEFAULT TRUE,
    UNIQUE (code_system_id, concept_code)
);
COMMENT ON TABLE stg.dm_concept IS 'Danh mục khái niệm y khoa: mỗi mã trong mỗi hệ thống là một dòng';
COMMENT ON COLUMN stg.dm_concept.concept_code IS 'Giá trị mã, vd: 10509002 (SNOMED), 8302-2 (LOINC), 1014676 (RxNorm)';
COMMENT ON COLUMN stg.dm_concept.ten_chuan IS 'Tên chuẩn hóa của khái niệm';
COMMENT ON COLUMN stg.dm_concept.la_hoat_dong IS 'TRUE = khái niệm còn hiệu lực';

-- 1.3. Phân loại khái niệm theo miền sử dụng
DROP TABLE IF EXISTS stg.dm_concept_domain CASCADE;
CREATE TABLE stg.dm_concept_domain (
    concept_id         BIGINT       NOT NULL REFERENCES stg.dm_concept(concept_id),
    domain_code        VARCHAR(30)  NOT NULL,
    semantic_class     VARCHAR(30),
    nguon_phan_loai    VARCHAR(30),
    do_tin_cay_pl      DECIMAL(3,2),
    ghi_chu_pl         VARCHAR(500),
    PRIMARY KEY (concept_id, domain_code)
);
COMMENT ON TABLE stg.dm_concept_domain IS 'Phân loại khái niệm theo miền sử dụng (condition, procedure, observation, medication...)';
COMMENT ON COLUMN stg.dm_concept_domain.domain_code IS 'Mã miền: condition, procedure, medication_reason, observation, vaccine, allergen...';
COMMENT ON COLUMN stg.dm_concept_domain.semantic_class IS 'Lớp ngữ nghĩa: disorder, finding, social_history, symptom, procedure, drug, vaccine, unknown';
COMMENT ON COLUMN stg.dm_concept_domain.nguon_phan_loai IS 'Nguồn phân loại: source_description, curated, external_terminology';
COMMENT ON COLUMN stg.dm_concept_domain.do_tin_cay_pl IS 'Độ tin cậy phân loại (0.00 - 1.00)';

-- 1.4. Tổ chức y tế (bệnh viện, phòng khám...)
DROP TABLE IF EXISTS stg.dm_to_chuc CASCADE;
CREATE TABLE stg.dm_to_chuc (
    to_chuc_id         UUID PRIMARY KEY,
    ten_to_chuc        VARCHAR(300),
    dia_chi            VARCHAR(300),
    thanh_pho          VARCHAR(100),
    bang               VARCHAR(50),
    ma_buu_dien        VARCHAR(30),
    vi_do              DECIMAL(10,7),
    kinh_do            DECIMAL(10,7),
    so_dien_thoai      VARCHAR(50),
    doanh_thu_bao_cao  NUMERIC(18,2),
    so_luot_phuc_vu    INTEGER
);
COMMENT ON TABLE stg.dm_to_chuc IS 'Danh mục cơ sở y tế: bệnh viện, phòng khám, trung tâm y tế';
COMMENT ON COLUMN stg.dm_to_chuc.doanh_thu_bao_cao IS 'Doanh thu do Synthea báo cáo (snapshot, không tính từ event)';
COMMENT ON COLUMN stg.dm_to_chuc.so_luot_phuc_vu IS 'Số lượt khám tổ chức đã phục vụ (Synthea báo cáo)';

-- 1.5. Nhân viên y tế (bác sĩ, điều dưỡng...)
DROP TABLE IF EXISTS stg.dm_nhan_vien CASCADE;
CREATE TABLE stg.dm_nhan_vien (
    nhan_vien_id       UUID PRIMARY KEY,
    to_chuc_id         UUID         NOT NULL REFERENCES stg.dm_to_chuc(to_chuc_id),
    ten_nhan_vien      VARCHAR(200),
    gioi_tinh          VARCHAR(10),
    chuyen_khoa        VARCHAR(100),
    so_luot_phuc_vu    INTEGER
);
COMMENT ON TABLE stg.dm_nhan_vien IS 'Danh mục nhân viên y tế: bác sĩ, điều dưỡng, chuyên viên';
COMMENT ON COLUMN stg.dm_nhan_vien.chuyen_khoa IS 'Chuyên khoa (giá trị nguồn từ Synthea, chưa chuẩn hóa)';
COMMENT ON COLUMN stg.dm_nhan_vien.so_luot_phuc_vu IS 'Số lượt khám nhân viên đã phục vụ (Synthea báo cáo)';

-- 1.6. Đơn vị bảo hiểm (Medicare, Medicaid, thương mại...)
DROP TABLE IF EXISTS stg.dm_bao_hiem CASCADE;
CREATE TABLE stg.dm_bao_hiem (
    bh_id              UUID PRIMARY KEY,
    ten_bao_hiem       VARCHAR(200),
    loai_bh            VARCHAR(20),
    bang_tru_so        VARCHAR(50),
    tien_chi_tra_bc    NUMERIC(18,2),
    doanh_thu_bc       NUMERIC(18,2),
    so_kh_duy_nhat     INTEGER,
    so_thang_tv        INTEGER
);
COMMENT ON TABLE stg.dm_bao_hiem IS 'Danh mục đơn vị bảo hiểm: Medicare, Medicaid, thương mại, NO_INSURANCE';
COMMENT ON COLUMN stg.dm_bao_hiem.loai_bh IS 'Loại bảo hiểm: government, commercial, none, unknown';
COMMENT ON COLUMN stg.dm_bao_hiem.tien_chi_tra_bc IS 'Tổng tiền bảo hiểm đã chi trả (Synthea báo cáo)';
COMMENT ON COLUMN stg.dm_bao_hiem.doanh_thu_bc IS 'Doanh thu báo cáo (Synthea)';
COMMENT ON COLUMN stg.dm_bao_hiem.so_kh_duy_nhat IS 'Số khách hàng duy nhất';
COMMENT ON COLUMN stg.dm_bao_hiem.so_thang_tv IS 'Số tháng-thành-viên (member-months)';

-- 1.7. Khoa/phòng
DROP TABLE IF EXISTS stg.dm_khoa CASCADE;
CREATE TABLE stg.dm_khoa (
    khoa_id    INTEGER PRIMARY KEY,
    ten_khoa   VARCHAR(100)
);
COMMENT ON TABLE stg.dm_khoa IS 'Danh mục khoa/phòng trong bệnh viện';

-- 1.8. Loại claim
DROP TABLE IF EXISTS stg.dm_loai_claim CASCADE;
CREATE TABLE stg.dm_loai_claim (
    loai_claim_id   INTEGER PRIMARY KEY,
    ten_loai_claim  VARCHAR(100)
);
COMMENT ON TABLE stg.dm_loai_claim IS 'Danh mục loại claim (institutional, professional...)';


-- ============================================================
-- NHÓM 2: NỀN TẢNG (nt_) — Core Entities
-- ============================================================

-- 2.1. Bệnh nhân
DROP TABLE IF EXISTS stg.nt_benh_nhan CASCADE;
CREATE TABLE stg.nt_benh_nhan (
    benh_nhan_id       UUID PRIMARY KEY,
    ngay_sinh          DATE,
    ngay_mat           DATE,
    ho                 VARCHAR(100),
    ten                VARCHAR(100),
    gioi_tinh          VARCHAR(10),
    chung_toc_nguon    VARCHAR(20),
    dan_toc            VARCHAR(20),
    tinh_trang_hon_nhan VARCHAR(50),
    noi_sinh           VARCHAR(200),
    dia_chi            VARCHAR(300),
    thanh_pho          VARCHAR(100),
    bang               VARCHAR(50),
    quan_huyen         VARCHAR(100),
    ma_buu_dien        VARCHAR(20),
    vi_do              DECIMAL(10,7),
    kinh_do            DECIMAL(10,7),
    tong_chi_phi_yte   NUMERIC(18,2),
    tong_tien_bh       NUMERIC(18,2)
);
COMMENT ON TABLE stg.nt_benh_nhan IS 'Hồ sơ bệnh nhân — bảng trung tâm của toàn bộ mô hình';
COMMENT ON COLUMN stg.nt_benh_nhan.ngay_mat IS 'Ngày tử vong. NULL = chưa ghi nhận tử vong trong dataset';
COMMENT ON COLUMN stg.nt_benh_nhan.chung_toc_nguon IS 'Mã chủng tộc nguồn từ Synthea (white/M/S — chưa chuẩn hóa)';
COMMENT ON COLUMN stg.nt_benh_nhan.tong_chi_phi_yte IS 'Tổng chi phí y tế suốt đời (Synthea báo cáo)';
COMMENT ON COLUMN stg.nt_benh_nhan.tong_tien_bh IS 'Tổng tiền bảo hiểm chi trả (Synthea báo cáo)';

-- 2.2. Lượt khám
DROP TABLE IF EXISTS stg.nt_luot_kham CASCADE;
CREATE TABLE stg.nt_luot_kham (
    luot_kham_id        UUID PRIMARY KEY,
    benh_nhan_id        UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    to_chuc_id          UUID         REFERENCES stg.dm_to_chuc(to_chuc_id),
    nhan_vien_id        UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id),
    bh_id               UUID         REFERENCES stg.dm_bao_hiem(bh_id),
    ma_loai_kham        VARCHAR(20),
    kn_kham_id          BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_bat_dau   TIMESTAMPTZ,
    thoi_diem_ket_thuc  TIMESTAMPTZ,
    chi_phi_co_ban      NUMERIC(18,2),
    tong_chi_phi_claim  NUMERIC(18,2),
    tien_bh_chi_tra     NUMERIC(18,2),
    kn_ly_do_id         BIGINT       REFERENCES stg.dm_concept(concept_id),
    mo_ta_ly_do         VARCHAR(500)
);
COMMENT ON TABLE stg.nt_luot_kham IS 'Lượt khám — sự kiện trung tâm: mỗi dòng là một lần bệnh nhân tương tác với hệ thống y tế';
COMMENT ON COLUMN stg.nt_luot_kham.ma_loai_kham IS 'Loại khám: wellness, ambulatory, emergency, inpatient, outpatient, urgentcare';
COMMENT ON COLUMN stg.nt_luot_kham.kn_kham_id IS 'FK → dm_concept: mã SNOMED CT của loại encounter';
COMMENT ON COLUMN stg.nt_luot_kham.chi_phi_co_ban IS 'Chi phí cơ bản của lượt khám (Synthea: $129.16 hoặc $77.49)';
COMMENT ON COLUMN stg.nt_luot_kham.tong_chi_phi_claim IS 'Tổng chi phí claim cho lượt khám này';
COMMENT ON COLUMN stg.nt_luot_kham.tien_bh_chi_tra IS 'Số tiền bảo hiểm chi trả. Cảnh báo: ~70% = $0';
COMMENT ON COLUMN stg.nt_luot_kham.kn_ly_do_id IS 'FK → dm_concept: mã SNOMED CT lý do khám (REASONCODE)';


-- ============================================================
-- NHÓM 3: LÂM SÀNG (ls_) — Clinical Events
-- ============================================================

-- 3.1. Chẩn đoán
DROP TABLE IF EXISTS stg.ls_chan_doan CASCADE;
CREATE TABLE stg.ls_chan_doan (
    cd_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id     UUID    NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id     UUID    REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_chan_doan_id  BIGINT  REFERENCES stg.dm_concept(concept_id),
    ngay_bat_dau     DATE,
    ngay_ket_thuc    DATE,
    hash_nguon       CHAR(32) NOT NULL UNIQUE
);
COMMENT ON TABLE stg.ls_chan_doan IS 'Sự kiện chẩn đoán: mỗi dòng là một chẩn đoán/tình trạng sức khỏe của bệnh nhân';
COMMENT ON COLUMN stg.ls_chan_doan.ngay_ket_thuc IS 'Ngày kết thúc. NULL = chẩn đoán đang active (chưa khỏi)';
COMMENT ON COLUMN stg.ls_chan_doan.hash_nguon IS 'Hash dòng nguồn từ CSV để audit lineage';

-- 3.2. Đơn thuốc
DROP TABLE IF EXISTS stg.ls_don_thuoc CASCADE;
CREATE TABLE stg.ls_don_thuoc (
    dt_id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id       UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id       UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    bh_id              UUID         REFERENCES stg.dm_bao_hiem(bh_id),
    kn_thuoc_id        BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_bat_dau  TIMESTAMPTZ,
    thoi_diem_ket_thuc TIMESTAMPTZ,
    chi_phi_co_ban     NUMERIC(18,2),
    tien_bh_chi_tra    NUMERIC(18,2),
    so_lan_cap         INTEGER,
    tong_chi_phi       NUMERIC(18,2),
    kn_ly_do_id        BIGINT       REFERENCES stg.dm_concept(concept_id),
    hash_nguon         CHAR(32) NOT NULL UNIQUE
);
COMMENT ON TABLE stg.ls_don_thuoc IS 'Đơn thuốc: mỗi dòng là một lần kê đơn thuốc (mã RxNorm)';
COMMENT ON COLUMN stg.ls_don_thuoc.so_lan_cap IS 'Số lần cấp phát (dispenses)';
COMMENT ON COLUMN stg.ls_don_thuoc.tong_chi_phi IS 'Tổng chi phí thuốc = chi_phi_co_ban × so_lan_cap (xấp xỉ)';
COMMENT ON COLUMN stg.ls_don_thuoc.tien_bh_chi_tra IS 'Bảo hiểm chi trả. Cảnh báo: ~87% = $0';
COMMENT ON COLUMN stg.ls_don_thuoc.kn_ly_do_id IS 'FK → dm_concept: mã SNOMED CT lý do kê đơn';

-- 3.3. Xét nghiệm & chỉ số
DROP TABLE IF EXISTS stg.ls_xet_nghiem CASCADE;
CREATE TABLE stg.ls_xet_nghiem (
    xn_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id     UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id     UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_xn_id         BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_do     TIMESTAMPTZ,
    ma_nhom_xn       VARCHAR(30),
    value_type       VARCHAR(10),
    gia_tri_so       NUMERIC(30,10),
    gia_tri_chu      VARCHAR(500),
    ma_don_vi        VARCHAR(20),
    gia_tri_nguon    VARCHAR(500),
    hash_nguon       CHAR(32) NOT NULL UNIQUE
);
COMMENT ON TABLE stg.ls_xet_nghiem IS 'Xét nghiệm & chỉ số: kết quả đo lường lâm sàng (mã LOINC), bảng lớn nhất (~531K dòng)';
COMMENT ON COLUMN stg.ls_xet_nghiem.ma_nhom_xn IS 'Nhóm: laboratory, vital-signs, survey, exam, social-history, imaging, therapy';
COMMENT ON COLUMN stg.ls_xet_nghiem.value_type IS 'Kiểu giá trị: numeric hoặc text';
COMMENT ON COLUMN stg.ls_xet_nghiem.gia_tri_so IS 'Giá trị số (chỉ điền khi value_type = numeric)';
COMMENT ON COLUMN stg.ls_xet_nghiem.gia_tri_chu IS 'Giá trị text (chỉ điền khi value_type = text)';
COMMENT ON COLUMN stg.ls_xet_nghiem.gia_tri_nguon IS 'Giá trị gốc từ CSV (VALUE)';
COMMENT ON COLUMN stg.ls_xet_nghiem.hash_nguon IS 'Hash deterministic của toàn bộ dòng nguồn và số thứ tự dòng trùng';

-- 3.4. Thủ thuật
DROP TABLE IF EXISTS stg.ls_thu_thuat CASCADE;
CREATE TABLE stg.ls_thu_thuat (
    tt_id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id       UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id       UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_thu_thuat_id    BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_bat_dau  TIMESTAMPTZ,
    thoi_diem_ket_thuc TIMESTAMPTZ,
    chi_phi_co_ban     NUMERIC(18,2),
    kn_ly_do_id        BIGINT       REFERENCES stg.dm_concept(concept_id),
    hash_nguon         CHAR(32) NOT NULL UNIQUE
);
COMMENT ON TABLE stg.ls_thu_thuat IS 'Thủ thuật y tế: mỗi dòng là một can thiệp/thủ thuật (mã SNOMED CT)';
COMMENT ON COLUMN stg.ls_thu_thuat.kn_ly_do_id IS 'FK → dm_concept: mã SNOMED CT lý do thực hiện thủ thuật';

-- 3.5. Dị ứng
DROP TABLE IF EXISTS stg.ls_di_ung CASCADE;
CREATE TABLE stg.ls_di_ung (
    du_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id   UUID    NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id   UUID    REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_di_ung_id   BIGINT  REFERENCES stg.dm_concept(concept_id),
    ngay_ghi_nhan  DATE,
    loai_du        VARCHAR(20),
    nhom_du        VARCHAR(20),
    hash_nguon     VARCHAR(64)
);
COMMENT ON TABLE stg.ls_di_ung IS 'Dị ứng: mỗi dòng là một hồ sơ dị ứng của bệnh nhân (mã SNOMED CT)';
COMMENT ON COLUMN stg.ls_di_ung.loai_du IS 'Loại: allergy hoặc intolerance';
COMMENT ON COLUMN stg.ls_di_ung.nhom_du IS 'Nhóm: environment, food, medication';

-- 3.6. Phản ứng dị ứng (tách từ REACTION1, REACTION2)
DROP TABLE IF EXISTS stg.ls_phan_ung CASCADE;
CREATE TABLE stg.ls_phan_ung (
    pu_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    du_id            BIGINT       NOT NULL REFERENCES stg.ls_di_ung(du_id),
    ten_phan_ung     VARCHAR(200),
    mo_ta_phan_ung   VARCHAR(500),
    muc_do           VARCHAR(20)
);
COMMENT ON TABLE stg.ls_phan_ung IS 'Phản ứng dị ứng: mỗi dòng là một phản ứng của một dị ứng';
COMMENT ON COLUMN stg.ls_phan_ung.muc_do IS 'Mức độ nghiêm trọng: MILD, MODERATE, SEVERE';

-- 3.7. Kế hoạch chăm sóc
DROP TABLE IF EXISTS stg.ls_ke_hoach_cs CASCADE;
CREATE TABLE stg.ls_ke_hoach_cs (
    khcs_id         UUID PRIMARY KEY,
    benh_nhan_id    UUID   NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id    UUID   REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_ke_hoach_id  BIGINT REFERENCES stg.dm_concept(concept_id),
    ngay_bat_dau    DATE,
    ngay_ket_thuc   DATE,
    kn_ly_do_id     BIGINT REFERENCES stg.dm_concept(concept_id)
);
COMMENT ON TABLE stg.ls_ke_hoach_cs IS 'Kế hoạch chăm sóc: mỗi dòng là một care plan của bệnh nhân (mã SNOMED CT)';

-- 3.8. Tiêm chủng
DROP TABLE IF EXISTS stg.ls_tiem_chung CASCADE;
CREATE TABLE stg.ls_tiem_chung (
    tc_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id   UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id   UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_vaccine_id  BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_tiem TIMESTAMPTZ,
    chi_phi_co_ban NUMERIC(18,2)
);
COMMENT ON TABLE stg.ls_tiem_chung IS 'Tiêm chủng: mỗi dòng là một mũi tiêm vaccine (mã CVX)';

-- 3.9. Thiết bị y tế cấy ghép
DROP TABLE IF EXISTS stg.ls_thiet_bi_cay CASCADE;
CREATE TABLE stg.ls_thiet_bi_cay (
    tbc_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id   UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id   UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_tb_id       BIGINT       REFERENCES stg.dm_concept(concept_id),
    thoi_diem_cay  TIMESTAMPTZ,
    thoi_diem_go   TIMESTAMPTZ,
    ma_udi         VARCHAR(200)
);
COMMENT ON TABLE stg.ls_thiet_bi_cay IS 'Thiết bị y tế cấy ghép: pacemaker, stent, defibrillator... (mã SNOMED CT + UDI)';
COMMENT ON COLUMN stg.ls_thiet_bi_cay.thoi_diem_go IS 'Thời điểm tháo/gỡ. NULL = thiết bị vĩnh viễn (đang hiện diện trong mô phỏng)';
COMMENT ON COLUMN stg.ls_thiet_bi_cay.ma_udi IS 'Unique Device Identifier — mã FDA của thiết bị';

-- 3.10. Vật tư y tế
DROP TABLE IF EXISTS stg.ls_vat_tu CASCADE;
CREATE TABLE stg.ls_vat_tu (
    vt_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id   UUID    NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id   UUID    REFERENCES stg.nt_luot_kham(luot_kham_id),
    kn_vt_id       BIGINT  REFERENCES stg.dm_concept(concept_id),
    ngay_su_dung   DATE,
    so_luong       INTEGER NOT NULL CHECK (so_luong >= 0)
);
COMMENT ON TABLE stg.ls_vat_tu IS 'Vật tư y tế: khẩu trang, găng tay, gown... (mã SNOMED CT)';


-- ============================================================
-- NHÓM 4: BẢO HIỂM (bh_) — Insurance & Coverage
-- ============================================================

-- 4.1. Giai đoạn bảo hiểm
DROP TABLE IF EXISTS stg.bh_giai_doan CASCADE;
CREATE TABLE stg.bh_giai_doan (
    gd_id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benh_nhan_id       UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    ma_thanh_vien      UUID,
    thoi_diem_bat_dau  TIMESTAMPTZ,
    thoi_diem_ket_thuc TIMESTAMPTZ,
    loai_so_huu        VARCHAR(20),
    ten_chu_so_huu     VARCHAR(200)
);
COMMENT ON TABLE stg.bh_giai_doan IS 'Giai đoạn bảo hiểm: lịch sử coverage của bệnh nhân theo thời gian';
COMMENT ON COLUMN stg.bh_giai_doan.loai_so_huu IS 'Quyền sở hữu bảo hiểm: Self, Guardian, Spouse';

-- 4.2. Đơn vị chi trả trong giai đoạn
DROP TABLE IF EXISTS stg.bh_don_vi_chi_tra CASCADE;
CREATE TABLE stg.bh_don_vi_chi_tra (
    gd_id         BIGINT      NOT NULL REFERENCES stg.bh_giai_doan(gd_id),
    vai_tro_bh    VARCHAR(10) NOT NULL,
    bh_id         UUID        REFERENCES stg.dm_bao_hiem(bh_id),
    PRIMARY KEY (gd_id, vai_tro_bh)
);
COMMENT ON TABLE stg.bh_don_vi_chi_tra IS 'Đơn vị bảo hiểm chi trả trong từng giai đoạn (primary/secondary)';
COMMENT ON COLUMN stg.bh_don_vi_chi_tra.vai_tro_bh IS 'Vai trò: primary hoặc secondary';


-- ============================================================
-- NHÓM 5: THANH TOÁN (tt_) — Billing & Claims
-- ============================================================

-- 5.1. Yêu cầu thanh toán (claim)
DROP TABLE IF EXISTS stg.tt_yeu_cau CASCADE;
CREATE TABLE stg.tt_yeu_cau (
    yeu_cau_id               UUID PRIMARY KEY,
    benh_nhan_id             UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id             UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    nv_gui_id                UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id),
    nv_giam_sat_id           UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id),
    nv_gioi_thieu_id         UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id),
    khoa_id                  INTEGER      REFERENCES stg.dm_khoa(khoa_id),
    khoa_bn_id               INTEGER,
    thoi_diem_benh_hien_tai  TIMESTAMPTZ,
    thoi_diem_phuc_vu        TIMESTAMPTZ
);
COMMENT ON TABLE stg.tt_yeu_cau IS 'Yêu cầu thanh toán bảo hiểm (claim): mỗi dòng là một claim gửi đến payer';
COMMENT ON COLUMN stg.tt_yeu_cau.luot_kham_id IS 'Liên kết đến encounter qua APPOINTMENTID. 1 encounter có thể có nhiều claim';
COMMENT ON COLUMN stg.tt_yeu_cau.nv_gui_id IS 'Provider gửi claim (PROVIDERID)';
COMMENT ON COLUMN stg.tt_yeu_cau.nv_giam_sat_id IS 'Provider giám sát (SUPERVISINGPROVIDERID)';
COMMENT ON COLUMN stg.tt_yeu_cau.nv_gioi_thieu_id IS 'Provider giới thiệu (REFERRINGPROVIDERID — luôn NULL trong dataset hiện tại)';

-- 5.2. Trách nhiệm thanh toán (unpivot STATUS1/2/P)
DROP TABLE IF EXISTS stg.tt_trach_nhiem CASCADE;
CREATE TABLE stg.tt_trach_nhiem (
    yeu_cau_id         UUID         NOT NULL REFERENCES stg.tt_yeu_cau(yeu_cau_id),
    vai_tro_tn         VARCHAR(10)  NOT NULL,
    bh_id              UUID         REFERENCES stg.dm_bao_hiem(bh_id),
    bh_bn_id           UUID,
    loai_claim_id      INTEGER      REFERENCES stg.dm_loai_claim(loai_claim_id),
    trang_thai         VARCHAR(20),
    tien_con_no        NUMERIC(18,2),
    thoi_diem_gui_cuoi TIMESTAMPTZ,
    PRIMARY KEY (yeu_cau_id, vai_tro_tn)
);
COMMENT ON TABLE stg.tt_trach_nhiem IS 'Trách nhiệm thanh toán: mỗi dòng = 1 vai trò (primary/secondary/patient) trong 1 claim';
COMMENT ON COLUMN stg.tt_trach_nhiem.vai_tro_tn IS 'Vai trò: primary (STATUS1), secondary (STATUS2), patient (STATUSP)';
COMMENT ON COLUMN stg.tt_trach_nhiem.trang_thai IS 'Trạng thái claim: CLOSED, BILLED. 99.9% = CLOSED';
COMMENT ON COLUMN stg.tt_trach_nhiem.tien_con_no IS 'Số tiền còn nợ. Gần như luôn = 0 trong dataset hiện tại';

-- 5.3. Chẩn đoán trên claim (unpivot DIAGNOSIS1..8)
DROP TABLE IF EXISTS stg.tt_chan_doan CASCADE;
CREATE TABLE stg.tt_chan_doan (
    yeu_cau_id       UUID         NOT NULL REFERENCES stg.tt_yeu_cau(yeu_cau_id),
    thu_tu_cd        SMALLINT     NOT NULL CHECK (thu_tu_cd BETWEEN 1 AND 8),
    kn_chan_doan_id  BIGINT       REFERENCES stg.dm_concept(concept_id),
    ma_cd_nguon      VARCHAR(100),
    PRIMARY KEY (yeu_cau_id, thu_tu_cd)
);
COMMENT ON TABLE stg.tt_chan_doan IS 'Chẩn đoán trên claim: unpivot từ DIAGNOSIS1..8';
COMMENT ON COLUMN stg.tt_chan_doan.thu_tu_cd IS 'Thứ tự chẩn đoán: 1 = chính, 2..8 = phụ';
COMMENT ON COLUMN stg.tt_chan_doan.ma_cd_nguon IS 'Mã chẩn đoán gốc (có thể là ICD-10-CM hoặc SNOMED)';

-- 5.4. Giao dịch claim (transaction)
DROP TABLE IF EXISTS stg.tt_giao_dich CASCADE;
CREATE TABLE stg.tt_giao_dich (
    gdich_id             UUID PRIMARY KEY,
    yeu_cau_id           UUID         NOT NULL REFERENCES stg.tt_yeu_cau(yeu_cau_id),
    luot_kham_id         UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    so_dong_tinh_phi     INTEGER,
    loai_gdich           VARCHAR(20),
    so_tien              NUMERIC(18,2),
    pt_thanh_toan        VARCHAR(20),
    thoi_diem_tu         TIMESTAMPTZ,
    thoi_diem_den        TIMESTAMPTZ,
    noi_dv_id            UUID         REFERENCES stg.dm_to_chuc(to_chuc_id),
    kn_thu_thuat_id      BIGINT       REFERENCES stg.dm_concept(concept_id),
    so_don_vi            INTEGER,
    don_gia              NUMERIC(18,2),
    gdich_chuyen_di_id   UUID         REFERENCES stg.tt_giao_dich(gdich_id),
    tien_thanh_toan      NUMERIC(18,2),
    tien_dieu_chinh      NUMERIC(18,2),
    tien_chuyen          NUMERIC(18,2),
    tien_con_no          NUMERIC(18,2),
    nhan_vien_id         UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id),
    nv_giam_sat_id       UUID         REFERENCES stg.dm_nhan_vien(nhan_vien_id)
);
COMMENT ON TABLE stg.tt_giao_dich IS 'Giao dịch claim: mỗi dòng là một transaction (CHARGE, PAYMENT, TRANSFEROUT, TRANSFERIN)';
COMMENT ON COLUMN stg.tt_giao_dich.loai_gdich IS 'Loại giao dịch: CHARGE, PAYMENT, TRANSFEROUT, TRANSFERIN';
COMMENT ON COLUMN stg.tt_giao_dich.pt_thanh_toan IS 'Phương thức thanh toán: ECHECK, COPAY, CASH, CHECK, CC';
COMMENT ON COLUMN stg.tt_giao_dich.gdich_chuyen_di_id IS 'Self-FK: liên kết TRANSFEROUT → TRANSFERIN';
COMMENT ON COLUMN stg.tt_giao_dich.tien_dieu_chinh IS 'Tiền điều chỉnh — luôn NULL trong dataset hiện tại';

-- 5.5. Tham chiếu chẩn đoán trong giao dịch (unpivot DIAGNOSISREF1..4)
DROP TABLE IF EXISTS stg.tt_gdich_chan_doan CASCADE;
CREATE TABLE stg.tt_gdich_chan_doan (
    gdich_id           UUID     NOT NULL REFERENCES stg.tt_giao_dich(gdich_id),
    vi_tri_tham_chieu  SMALLINT NOT NULL CHECK (vi_tri_tham_chieu BETWEEN 1 AND 4),
    yeu_cau_id         UUID     NOT NULL,
    thu_tu_cd          SMALLINT NOT NULL CHECK (thu_tu_cd BETWEEN 1 AND 8),
    PRIMARY KEY (gdich_id, vi_tri_tham_chieu),
    FOREIGN KEY (yeu_cau_id, thu_tu_cd) REFERENCES stg.tt_chan_doan(yeu_cau_id, thu_tu_cd)
);
COMMENT ON TABLE stg.tt_gdich_chan_doan IS 'Tham chiếu chẩn đoán trong giao dịch: unpivot từ DIAGNOSISREF1..4';
COMMENT ON COLUMN stg.tt_gdich_chan_doan.vi_tri_tham_chieu IS 'Vị trí tham chiếu trong transaction (1..4)';
COMMENT ON COLUMN stg.tt_gdich_chan_doan.thu_tu_cd IS 'Trỏ đến thứ tự chẩn đoán (1..8) trong claim';


-- ============================================================
-- NHÓM 6: HÌNH ẢNH (ha_) — Imaging (DICOM)
-- ============================================================

-- 6.1. Phiên chụp (study)
DROP TABLE IF EXISTS stg.ha_phien_chup CASCADE;
CREATE TABLE stg.ha_phien_chup (
    phien_chup_id        UUID PRIMARY KEY,
    benh_nhan_id         UUID         NOT NULL REFERENCES stg.nt_benh_nhan(benh_nhan_id),
    luot_kham_id         UUID         REFERENCES stg.nt_luot_kham(luot_kham_id),
    thoi_diem_thuc_hien  TIMESTAMPTZ,
    ma_uid_series        VARCHAR(200),
    kn_vi_tri_id         BIGINT       REFERENCES stg.dm_concept(concept_id),
    phuong_thuc          VARCHAR(10),
    kn_thu_thuat_id      BIGINT       REFERENCES stg.dm_concept(concept_id)
);
COMMENT ON TABLE stg.ha_phien_chup IS 'Phiên chụp chẩn đoán hình ảnh: mỗi dòng là một DICOM study';
COMMENT ON COLUMN stg.ha_phien_chup.ma_uid_series IS 'DICOM Series UID';
COMMENT ON COLUMN stg.ha_phien_chup.kn_vi_tri_id IS 'FK → dm_concept: mã SNOMED CT vị trí giải phẫu (BODYSITE)';
COMMENT ON COLUMN stg.ha_phien_chup.phuong_thuc IS 'Phương thức chụp: CT, US, DX, CR (DICOM modality)';

-- 6.2. Ảnh (instance)
DROP TABLE IF EXISTS stg.ha_anh CASCADE;
CREATE TABLE stg.ha_anh (
    anh_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    phien_chup_id  UUID         NOT NULL REFERENCES stg.ha_phien_chup(phien_chup_id),
    ma_uid_anh     VARCHAR(200),
    kn_sop_id      BIGINT       REFERENCES stg.dm_concept(concept_id)
);
COMMENT ON TABLE stg.ha_anh IS 'Ảnh DICOM: mỗi dòng là một instance/ảnh trong một phiên chụp';
COMMENT ON COLUMN stg.ha_anh.ma_uid_anh IS 'DICOM Instance UID';
COMMENT ON COLUMN stg.ha_anh.kn_sop_id IS 'FK → dm_concept: DICOM SOP Class';


-- ============================================================
-- INDEXES cho hiệu năng truy vấn
-- ============================================================

-- nt_luot_kham
CREATE INDEX IF NOT EXISTS idx_lk_benh_nhan    ON stg.nt_luot_kham(benh_nhan_id, thoi_diem_bat_dau);
CREATE INDEX IF NOT EXISTS idx_lk_to_chuc     ON stg.nt_luot_kham(to_chuc_id, thoi_diem_bat_dau);
CREATE INDEX IF NOT EXISTS idx_lk_loai_kham   ON stg.nt_luot_kham(ma_loai_kham, thoi_diem_bat_dau);

-- ls_chan_doan
CREATE INDEX IF NOT EXISTS idx_cd_benh_nhan   ON stg.ls_chan_doan(benh_nhan_id, ngay_bat_dau);
CREATE INDEX IF NOT EXISTS idx_cd_luot_kham   ON stg.ls_chan_doan(luot_kham_id);
CREATE INDEX IF NOT EXISTS idx_cd_concept     ON stg.ls_chan_doan(kn_chan_doan_id);

-- ls_don_thuoc
CREATE INDEX IF NOT EXISTS idx_dt_benh_nhan   ON stg.ls_don_thuoc(benh_nhan_id, thoi_diem_bat_dau);
CREATE INDEX IF NOT EXISTS idx_dt_luot_kham   ON stg.ls_don_thuoc(luot_kham_id);

-- ls_xet_nghiem
CREATE INDEX IF NOT EXISTS idx_xn_benh_nhan   ON stg.ls_xet_nghiem(benh_nhan_id, thoi_diem_do);
CREATE INDEX IF NOT EXISTS idx_xn_luot_kham   ON stg.ls_xet_nghiem(luot_kham_id);
CREATE INDEX IF NOT EXISTS idx_xn_nhom        ON stg.ls_xet_nghiem(ma_nhom_xn, thoi_diem_do);

-- ls_thu_thuat
CREATE INDEX IF NOT EXISTS idx_tt_benh_nhan   ON stg.ls_thu_thuat(benh_nhan_id, thoi_diem_bat_dau);
CREATE INDEX IF NOT EXISTS idx_tt_luot_kham   ON stg.ls_thu_thuat(luot_kham_id);

-- bh_giai_doan
CREATE INDEX IF NOT EXISTS idx_gd_benh_nhan   ON stg.bh_giai_doan(benh_nhan_id, thoi_diem_bat_dau, thoi_diem_ket_thuc);

-- tt_yeu_cau
CREATE INDEX IF NOT EXISTS idx_yc_benh_nhan   ON stg.tt_yeu_cau(benh_nhan_id, thoi_diem_phuc_vu);
CREATE INDEX IF NOT EXISTS idx_yc_luot_kham   ON stg.tt_yeu_cau(luot_kham_id);
CREATE INDEX IF NOT EXISTS idx_yc_nv_gui      ON stg.tt_yeu_cau(nv_gui_id);

-- tt_trach_nhiem
CREATE INDEX IF NOT EXISTS idx_tn_bh          ON stg.tt_trach_nhiem(bh_id, trang_thai);

-- tt_giao_dich
CREATE INDEX IF NOT EXISTS idx_gd_yeu_cau     ON stg.tt_giao_dich(yeu_cau_id, loai_gdich);
CREATE INDEX IF NOT EXISTS idx_gd_luot_kham   ON stg.tt_giao_dich(luot_kham_id, thoi_diem_tu);
CREATE INDEX IF NOT EXISTS idx_gd_nhan_vien   ON stg.tt_giao_dich(nhan_vien_id);

-- ha_phien_chup
CREATE INDEX IF NOT EXISTS idx_hpc_benh_nhan  ON stg.ha_phien_chup(benh_nhan_id, thoi_diem_thuc_hien);
CREATE INDEX IF NOT EXISTS idx_ha_phien_chup  ON stg.ha_anh(phien_chup_id);


-- ============================================================
-- QUARANTINE VIEW — sự kiện core có khoảng thời gian không hợp lệ
-- Dòng nguồn vẫn được giữ để bảo toàn lineage và row count.
-- ============================================================
CREATE OR REPLACE VIEW stg.vw_cach_ly_core AS
SELECT
    'luot_kham'::varchar(30) AS loai_su_kien,
    luot_kham_id::text AS khoa_nguon,
    'thoi_diem_ket_thuc_truoc_bat_dau'::varchar(100) AS ly_do,
    thoi_diem_bat_dau,
    thoi_diem_ket_thuc
FROM stg.nt_luot_kham
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau
UNION ALL
SELECT
    'chan_doan', hash_nguon::text, 'ngay_ket_thuc_truoc_bat_dau',
    ngay_bat_dau::timestamptz, ngay_ket_thuc::timestamptz
FROM stg.ls_chan_doan
WHERE ngay_ket_thuc < ngay_bat_dau
UNION ALL
SELECT
    'ke_don_thuoc', hash_nguon::text, 'thoi_diem_ket_thuc_truoc_bat_dau',
    thoi_diem_bat_dau, thoi_diem_ket_thuc
FROM stg.ls_don_thuoc
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau
UNION ALL
SELECT
    'thu_thuat', hash_nguon::text, 'thoi_diem_ket_thuc_truoc_bat_dau',
    thoi_diem_bat_dau, thoi_diem_ket_thuc
FROM stg.ls_thu_thuat
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau;

COMMENT ON VIEW stg.vw_cach_ly_core IS 'Các event Core Analytics có ngày kết thúc trước ngày bắt đầu; giữ nguyên dòng nguồn nhưng không tính duration';


-- ============================================================
-- Verification
-- ============================================================
-- SELECT tablename FROM pg_tables WHERE schemaname = 'stg' ORDER BY tablename;
-- Expected: 29 tables
