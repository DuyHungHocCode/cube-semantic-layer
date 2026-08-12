-- ============================================================
-- 07_load_bh.sql
-- Synthea-Cube-Analytics — Load Bảo Hiểm (bh_*) Tables
-- ============================================================
-- Data flow: source.payer_transitions → stg.bh_giai_doan + stg.bh_don_vi_chi_tra
-- Prerequisite: 04_load_dm.sql + 05_load_nt.sql đã chạy
-- Usage:
--   psql -U synthea -d synthea -f db/stg/07_load_bh.sql
-- ============================================================

BEGIN;

-- Temp table lưu dữ liệu nguồn + hash để dùng chung cho cả 2 bảng
CREATE TEMP TABLE _tmp_bh_src ON COMMIT DROP AS
SELECT
    NULLIF(PATIENT, '')::uuid            AS benh_nhan_id,
    NULLIF(MEMBERID, '')::uuid            AS ma_thanh_vien,
    NULLIF(START_YEAR, '')::timestamptz   AS thoi_diem_bat_dau,
    NULLIF(END_YEAR, '')::timestamptz     AS thoi_diem_ket_thuc,
    NULLIF(OWNERSHIP, '')                 AS loai_so_huu,
    NULLIF(OWNERNAME, '')                 AS ten_chu_so_huu,
    CASE WHEN NULLIF(PAYER, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(PAYER, '')::uuid END AS payer_id,
    CASE WHEN NULLIF(SECONDARY_PAYER, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(SECONDARY_PAYER, '')::uuid END AS secondary_payer_id,
    -- Composite key để join ngược: (benh_nhan_id, thoi_diem_bat_dau, loai_so_huu)
    ROW_NUMBER() OVER (ORDER BY PATIENT, START_YEAR, END_YEAR, PAYER) AS rn
FROM source.payer_transitions
WHERE NULLIF(PATIENT, '') IS NOT NULL;

-- ============================================================
-- 1. bh_giai_doan — Giai đoạn bảo hiểm
-- ============================================================
TRUNCATE stg.bh_giai_doan CASCADE;

INSERT INTO stg.bh_giai_doan (benh_nhan_id, ma_thanh_vien, thoi_diem_bat_dau, thoi_diem_ket_thuc, loai_so_huu, ten_chu_so_huu)
SELECT benh_nhan_id, ma_thanh_vien, thoi_diem_bat_dau, thoi_diem_ket_thuc, loai_so_huu, ten_chu_so_huu
FROM _tmp_bh_src
ORDER BY rn;

-- ============================================================
-- 2. bh_don_vi_chi_tra — Đơn vị chi trả (unpivot primary/secondary)
-- ============================================================
TRUNCATE stg.bh_don_vi_chi_tra CASCADE;

-- Tạo ánh xạ gd_id ↔ rn từ kết quả INSERT vừa rồi
-- Do gd_id là IDENTITY GENERATED ALWAYS, thứ tự INSERT khớp với ORDER BY rn
CREATE TEMP TABLE _tmp_gd_map ON COMMIT DROP AS
SELECT gd_id, ROW_NUMBER() OVER (ORDER BY gd_id) AS rn
FROM stg.bh_giai_doan;

-- Primary payer
INSERT INTO stg.bh_don_vi_chi_tra (gd_id, vai_tro_bh, bh_id)
SELECT m.gd_id, 'primary', s.payer_id
FROM _tmp_bh_src s
JOIN _tmp_gd_map m ON m.rn = s.rn
WHERE s.payer_id IS NOT NULL;

-- Secondary payer
INSERT INTO stg.bh_don_vi_chi_tra (gd_id, vai_tro_bh, bh_id)
SELECT m.gd_id, 'secondary', s.secondary_payer_id
FROM _tmp_bh_src s
JOIN _tmp_gd_map m ON m.rn = s.rn
WHERE s.secondary_payer_id IS NOT NULL;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'bh_giai_doan'       AS bang, COUNT(*) AS so_dong FROM stg.bh_giai_doan
UNION ALL
SELECT 'bh_don_vi_chi_tra',  COUNT(*) FROM stg.bh_don_vi_chi_tra
ORDER BY bang;

COMMIT;
