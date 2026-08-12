-- ============================================================
-- 08_load_tt.sql
-- Synthea-Cube-Analytics — Load Thanh Toán (tt_*) Tables
-- ============================================================
-- Data flow: source.claims → tt_yeu_cau, tt_trach_nhiem, tt_chan_doan
--            source.claims_transactions → tt_giao_dich, tt_gdich_chan_doan
-- Prerequisite: 04_load_dm.sql + 05_load_nt.sql đã chạy
-- Usage:
--   psql -U synthea -d synthea -f db/stg/08_load_tt.sql
-- ============================================================

BEGIN;

-- ============================================================
-- 1. tt_yeu_cau — Yêu cầu thanh toán (từ claims.csv)
-- ============================================================
TRUNCATE stg.tt_yeu_cau CASCADE;

INSERT INTO stg.tt_yeu_cau (
    yeu_cau_id, benh_nhan_id, luot_kham_id,
    nv_gui_id, nv_giam_sat_id, nv_gioi_thieu_id,
    khoa_id, khoa_bn_id,
    thoi_diem_benh_hien_tai, thoi_diem_phuc_vu
)
SELECT
    NULLIF(Id, '')::uuid,
    NULLIF(PATIENTID, '')::uuid,
    NULLIF(APPOINTMENTID, '')::uuid,
    CASE WHEN NULLIF(PROVIDERID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(PROVIDERID, '')::uuid END,
    CASE WHEN NULLIF(SUPERVISINGPROVIDERID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(SUPERVISINGPROVIDERID, '')::uuid END,
    CASE WHEN NULLIF(REFERRINGPROVIDERID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(REFERRINGPROVIDERID, '')::uuid END,
    NULLIF(DEPARTMENTID, '')::int,
    NULLIF(PATIENTDEPARTMENTID, '')::int,
    NULLIF(CURRENTILLNESSDATE, '')::timestamptz,
    NULLIF(SERVICEDATE, '')::timestamptz
FROM source.claims
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 2. tt_trach_nhiem — Trách nhiệm thanh toán (unpivot 3 roles)
-- ============================================================
TRUNCATE stg.tt_trach_nhiem CASCADE;

-- Primary
INSERT INTO stg.tt_trach_nhiem (yeu_cau_id, vai_tro_tn, bh_id, bh_bn_id, loai_claim_id, trang_thai, tien_con_no, thoi_diem_gui_cuoi)
SELECT
    NULLIF(Id, '')::uuid,
    'primary',
    CASE WHEN NULLIF(PRIMARYPATIENTINSURANCEID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(PRIMARYPATIENTINSURANCEID, '')::uuid END,
    NULL,
    CASE WHEN NULLIF(HEALTHCARECLAIMTYPEID1, '')::int = 0 THEN NULL
         ELSE NULLIF(HEALTHCARECLAIMTYPEID1, '')::int END,
    NULLIF(STATUS1, ''),
    NULLIF(OUTSTANDING1, '')::numeric,
    NULLIF(LASTBILLEDDATE1, '')::timestamptz
FROM source.claims
WHERE NULLIF(Id, '') IS NOT NULL;

-- Secondary
INSERT INTO stg.tt_trach_nhiem (yeu_cau_id, vai_tro_tn, bh_id, bh_bn_id, loai_claim_id, trang_thai, tien_con_no, thoi_diem_gui_cuoi)
SELECT
    NULLIF(Id, '')::uuid,
    'secondary',
    CASE WHEN NULLIF(SECONDARYPATIENTINSURANCEID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(SECONDARYPATIENTINSURANCEID, '')::uuid END,
    NULL,
    CASE WHEN NULLIF(HEALTHCARECLAIMTYPEID2, '')::int = 0 THEN NULL
         ELSE NULLIF(HEALTHCARECLAIMTYPEID2, '')::int END,
    NULLIF(STATUS2, ''),
    NULLIF(OUTSTANDING2, '')::numeric,
    NULLIF(LASTBILLEDDATE2, '')::timestamptz
FROM source.claims
WHERE NULLIF(Id, '') IS NOT NULL;

-- Patient
INSERT INTO stg.tt_trach_nhiem (yeu_cau_id, vai_tro_tn, bh_id, bh_bn_id, loai_claim_id, trang_thai, tien_con_no, thoi_diem_gui_cuoi)
SELECT
    NULLIF(Id, '')::uuid,
    'patient',
    NULL,
    NULL,
    NULL,
    NULLIF(STATUSP, ''),
    NULLIF(OUTSTANDINGP, '')::numeric,
    NULLIF(LASTBILLEDDATEP, '')::timestamptz
FROM source.claims
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 3. tt_chan_doan — Chẩn đoán trên claim (unpivot DIAGNOSIS1..8)
-- ============================================================
TRUNCATE stg.tt_chan_doan CASCADE;

-- Dùng UNION ALL 8 lần cho từng vị trí chẩn đoán
INSERT INTO stg.tt_chan_doan (yeu_cau_id, thu_tu_cd, kn_chan_doan_id, ma_cd_nguon)
SELECT NULLIF(Id, '')::uuid, 1, c.concept_id, NULLIF(DIAGNOSIS1, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS1, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS1, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 2, c.concept_id, NULLIF(DIAGNOSIS2, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS2, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS2, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 3, c.concept_id, NULLIF(DIAGNOSIS3, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS3, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS3, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 4, c.concept_id, NULLIF(DIAGNOSIS4, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS4, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS4, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 5, c.concept_id, NULLIF(DIAGNOSIS5, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS5, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS5, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 6, c.concept_id, NULLIF(DIAGNOSIS6, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS6, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS6, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 7, c.concept_id, NULLIF(DIAGNOSIS7, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS7, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS7, '') IS NOT NULL

UNION ALL
SELECT NULLIF(Id, '')::uuid, 8, c.concept_id, NULLIF(DIAGNOSIS8, '')
FROM source.claims s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.DIAGNOSIS8, '')
WHERE NULLIF(Id, '') IS NOT NULL AND NULLIF(DIAGNOSIS8, '') IS NOT NULL;

-- ============================================================
-- 4. tt_giao_dich — Giao dịch claim (từ claims_transactions.csv)
-- ============================================================
TRUNCATE stg.tt_giao_dich CASCADE;

-- Bước 1: INSERT tất cả giao dịch (không có gdich_chuyen_di_id)
INSERT INTO stg.tt_giao_dich (
    gdich_id, yeu_cau_id, luot_kham_id,
    so_dong_tinh_phi, loai_gdich, so_tien, pt_thanh_toan,
    thoi_diem_tu, thoi_diem_den,
    noi_dv_id, kn_thu_thuat_id,
    so_don_vi, don_gia,
    tien_thanh_toan, tien_dieu_chinh, tien_chuyen, tien_con_no,
    nhan_vien_id, nv_giam_sat_id
)
SELECT
    NULLIF(ID, '')::uuid,
    NULLIF(CLAIMID, '')::uuid,
    NULLIF(APPOINTMENTID, '')::uuid,
    NULLIF(CHARGEID, '')::int,
    NULLIF(TYPE, ''),
    NULLIF(AMOUNT, '')::numeric,
    NULLIF(METHOD, ''),
    NULLIF(FROMDATE, '')::timestamptz,
    NULLIF(TODATE, '')::timestamptz,
    CASE WHEN NULLIF(PLACEOFSERVICE, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(PLACEOFSERVICE, '')::uuid END,
    c.concept_id,
    NULLIF(UNITS, '')::int,
    NULLIF(UNITAMOUNT, '')::numeric,
    NULLIF(PAYMENTS, '')::numeric,
    NULLIF(ADJUSTMENTS, '')::numeric,
    NULLIF(TRANSFERS, '')::numeric,
    NULLIF(OUTSTANDING, '')::numeric,
    CASE WHEN NULLIF(PROVIDERID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(PROVIDERID, '')::uuid END,
    CASE WHEN NULLIF(SUPERVISINGPROVIDERID, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(SUPERVISINGPROVIDERID, '')::uuid END
FROM source.claims_transactions s
LEFT JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.PROCEDURECODE, '')
WHERE NULLIF(ID, '') IS NOT NULL;

-- Bước 2: Cập nhật self-FK gdich_chuyen_di_id cho TRANSFERIN
-- TRANSFERIN trỏ đến TRANSFEROUT tương ứng qua TRANSFEROUTID
-- Dùng CTE lọc trước để loại bỏ dòng có TRANSFEROUTID không phải UUID
WITH valid_transfers AS (
    SELECT
        NULLIF(ID, '')::uuid          AS gdich_id,
        NULLIF(TRANSFEROUTID, '')::uuid AS transfer_out_id
    FROM source.claims_transactions
    WHERE NULLIF(ID, '') ~ '^[0-9a-f]{8}-'
      AND NULLIF(TRANSFEROUTID, '') ~ '^[0-9a-f]{8}-'
      AND NULLIF(TYPE, '') = 'TRANSFERIN'
)
UPDATE stg.tt_giao_dich g_in
SET gdich_chuyen_di_id = g_out.gdich_id
FROM valid_transfers s
JOIN stg.tt_giao_dich g_out ON g_out.gdich_id = s.transfer_out_id
WHERE g_in.gdich_id = s.gdich_id;

-- ============================================================
-- 5. tt_gdich_chan_doan — Tham chiếu chẩn đoán trong giao dịch
--    (unpivot DIAGNOSISREF1..4)
-- ============================================================
TRUNCATE stg.tt_gdich_chan_doan CASCADE;

-- DIAGNOSISREF1
INSERT INTO stg.tt_gdich_chan_doan (gdich_id, vi_tri_tham_chieu, yeu_cau_id, thu_tu_cd)
SELECT
    NULLIF(s.ID, '')::uuid,
    1,
    NULLIF(s.CLAIMID, '')::uuid,
    NULLIF(s.DIAGNOSISREF1, '')::smallint
FROM source.claims_transactions s
WHERE NULLIF(s.ID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.CLAIMID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.DIAGNOSISREF1, '') IS NOT NULL

UNION ALL
SELECT
    NULLIF(s.ID, '')::uuid,
    2,
    NULLIF(s.CLAIMID, '')::uuid,
    NULLIF(s.DIAGNOSISREF2, '')::smallint
FROM source.claims_transactions s
WHERE NULLIF(s.ID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.CLAIMID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.DIAGNOSISREF2, '') IS NOT NULL

UNION ALL
SELECT
    NULLIF(s.ID, '')::uuid,
    3,
    NULLIF(s.CLAIMID, '')::uuid,
    NULLIF(s.DIAGNOSISREF3, '')::smallint
FROM source.claims_transactions s
WHERE NULLIF(s.ID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.CLAIMID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.DIAGNOSISREF3, '') IS NOT NULL

UNION ALL
SELECT
    NULLIF(s.ID, '')::uuid,
    4,
    NULLIF(s.CLAIMID, '')::uuid,
    NULLIF(s.DIAGNOSISREF4, '')::smallint
FROM source.claims_transactions s
WHERE NULLIF(s.ID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.CLAIMID, '') ~ '^[0-9a-f]{8}-'
  AND NULLIF(s.DIAGNOSISREF4, '') IS NOT NULL;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'tt_yeu_cau'         AS bang, COUNT(*) AS so_dong FROM stg.tt_yeu_cau
UNION ALL
SELECT 'tt_trach_nhiem',     COUNT(*) FROM stg.tt_trach_nhiem
UNION ALL
SELECT 'tt_chan_doan',       COUNT(*) FROM stg.tt_chan_doan
UNION ALL
SELECT 'tt_giao_dich',       COUNT(*) FROM stg.tt_giao_dich
UNION ALL
SELECT 'tt_gdich_chan_doan', COUNT(*) FROM stg.tt_gdich_chan_doan
ORDER BY bang;

COMMIT;
