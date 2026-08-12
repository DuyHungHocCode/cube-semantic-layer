-- ============================================================
-- 06_load_ls.sql
-- Synthea-Cube-Analytics — Load Lâm Sàng (ls_*) Tables
-- ============================================================
-- Data flow: source.* → stg.ls_* (10 tables)
-- Prerequisite: 04_load_dm.sql + 05_load_nt.sql đã chạy
-- Usage:
--   psql -U synthea -d synthea -f db/stg/06_load_ls.sql
-- ============================================================

BEGIN;

-- ============================================================
-- 1. ls_chan_doan — Chẩn đoán (từ conditions.csv)
-- ============================================================
TRUNCATE stg.ls_chan_doan CASCADE;

WITH nguon AS (
    SELECT s.*,
           ROW_NUMBER() OVER (
               PARTITION BY START, STOP, PATIENT, ENCOUNTER, CODE, DESCRIPTION
               ORDER BY s.ctid
           ) AS so_thu_tu_trung
    FROM source.conditions s
)
INSERT INTO stg.ls_chan_doan (benh_nhan_id, luot_kham_id, kn_chan_doan_id, ngay_bat_dau, ngay_ket_thuc, hash_nguon)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.START, '')::date,
    NULLIF(s.STOP, '')::date,
    md5(jsonb_build_array(
        s.START, s.STOP, s.PATIENT, s.ENCOUNTER, s.CODE,
        s.DESCRIPTION, s.so_thu_tu_trung
    )::text)
FROM nguon s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 2. ls_don_thuoc — Đơn thuốc (từ medications.csv)
-- ============================================================
TRUNCATE stg.ls_don_thuoc CASCADE;

WITH nguon AS (
    SELECT s.*,
           ROW_NUMBER() OVER (
               PARTITION BY START, STOP, PATIENT, PAYER, ENCOUNTER, CODE,
                            DESCRIPTION, BASE_COST, PAYER_COVERAGE, DISPENSES,
                            TOTALCOST, REASONCODE, REASONDESCRIPTION
               ORDER BY s.ctid
           ) AS so_thu_tu_trung
    FROM source.medications s
)
INSERT INTO stg.ls_don_thuoc (
    benh_nhan_id, luot_kham_id, bh_id, kn_thuoc_id,
    thoi_diem_bat_dau, thoi_diem_ket_thuc,
    chi_phi_co_ban, tien_bh_chi_tra, so_lan_cap, tong_chi_phi,
    kn_ly_do_id, hash_nguon
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    CASE WHEN NULLIF(s.PAYER, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(s.PAYER, '')::uuid END,
    c_med.concept_id,
    NULLIF(s.START, '')::timestamptz,
    NULLIF(s.STOP, '')::timestamptz,
    NULLIF(s.BASE_COST, '')::numeric,
    NULLIF(s.PAYER_COVERAGE, '')::numeric,
    NULLIF(s.DISPENSES, '')::int,
    NULLIF(s.TOTALCOST, '')::numeric,
    c_reason.concept_id,
    md5(jsonb_build_array(
        s.START, s.STOP, s.PATIENT, s.PAYER, s.ENCOUNTER, s.CODE,
        s.DESCRIPTION, s.BASE_COST, s.PAYER_COVERAGE, s.DISPENSES,
        s.TOTALCOST, s.REASONCODE, s.REASONDESCRIPTION, s.so_thu_tu_trung
    )::text)
FROM nguon s
JOIN stg.dm_code_system cs_rx ON cs_rx.system_code = 'RxNorm'
JOIN stg.dm_concept c_med ON c_med.code_system_id = cs_rx.code_system_id
                           AND c_med.concept_code = NULLIF(s.CODE, '')
LEFT JOIN stg.dm_code_system cs_sn ON cs_sn.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c_reason ON c_reason.code_system_id = cs_sn.code_system_id
                                   AND c_reason.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 3. ls_xet_nghiem — Xét nghiệm & chỉ số (từ observations.csv)
-- ============================================================
TRUNCATE stg.ls_xet_nghiem CASCADE;

WITH nguon AS (
    SELECT s.*,
           ROW_NUMBER() OVER (
               PARTITION BY DATE, PATIENT, ENCOUNTER, CATEGORY, CODE,
                            DESCRIPTION, VALUE, UNITS, TYPE
               ORDER BY s.ctid
           ) AS so_thu_tu_trung
    FROM source.observations s
)
INSERT INTO stg.ls_xet_nghiem (
    benh_nhan_id, luot_kham_id, kn_xn_id,
    thoi_diem_do, ma_nhom_xn, value_type,
    gia_tri_so, gia_tri_chu, ma_don_vi, gia_tri_nguon, hash_nguon
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.DATE, '')::timestamptz,
    NULLIF(s.CATEGORY, ''),
    NULLIF(s.TYPE, ''),
    CASE WHEN NULLIF(s.TYPE, '') = 'numeric'
         THEN NULLIF(s.VALUE, '')::numeric END,
    CASE WHEN NULLIF(s.TYPE, '') = 'text'
         THEN NULLIF(s.VALUE, '') END,
    NULLIF(s.UNITS, ''),
    NULLIF(s.VALUE, ''),
    md5(jsonb_build_array(
        s.DATE, s.PATIENT, s.ENCOUNTER, s.CATEGORY, s.CODE,
        s.DESCRIPTION, s.VALUE, s.UNITS, s.TYPE, s.so_thu_tu_trung
    )::text)
FROM nguon s
JOIN stg.dm_code_system cs ON cs.system_code = 'LOINC'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 4. ls_thu_thuat — Thủ thuật (từ procedures.csv)
-- ============================================================
TRUNCATE stg.ls_thu_thuat CASCADE;

WITH nguon AS (
    SELECT s.*,
           ROW_NUMBER() OVER (
               PARTITION BY START, STOP, PATIENT, ENCOUNTER, CODE,
                            DESCRIPTION, BASE_COST, REASONCODE, REASONDESCRIPTION
               ORDER BY s.ctid
           ) AS so_thu_tu_trung
    FROM source.procedures s
)
INSERT INTO stg.ls_thu_thuat (
    benh_nhan_id, luot_kham_id, kn_thu_thuat_id,
    thoi_diem_bat_dau, thoi_diem_ket_thuc, chi_phi_co_ban,
    kn_ly_do_id, hash_nguon
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c_proc.concept_id,
    NULLIF(s.START, '')::timestamptz,
    NULLIF(s.STOP, '')::timestamptz,
    NULLIF(s.BASE_COST, '')::numeric,
    c_reason.concept_id,
    md5(jsonb_build_array(
        s.START, s.STOP, s.PATIENT, s.ENCOUNTER, s.CODE,
        s.DESCRIPTION, s.BASE_COST, s.REASONCODE,
        s.REASONDESCRIPTION, s.so_thu_tu_trung
    )::text)
FROM nguon s
JOIN stg.dm_code_system cs_sn ON cs_sn.system_code = 'SNOMED'
JOIN stg.dm_concept c_proc ON c_proc.code_system_id = cs_sn.code_system_id
                            AND c_proc.concept_code = NULLIF(s.CODE, '')
LEFT JOIN stg.dm_code_system cs_rs ON cs_rs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c_reason ON c_reason.code_system_id = cs_rs.code_system_id
                                   AND c_reason.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 5. ls_di_ung — Dị ứng (từ allergies.csv)
-- ============================================================
TRUNCATE stg.ls_di_ung CASCADE;

INSERT INTO stg.ls_di_ung (
    benh_nhan_id, luot_kham_id, kn_di_ung_id,
    ngay_ghi_nhan, loai_du, nhom_du, hash_nguon
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.START, '')::date,
    NULLIF(s.TYPE, ''),
    NULLIF(s.CATEGORY, ''),
    md5(COALESCE(s.START,'') || '|' ||
        COALESCE(s.PATIENT,'') || '|' ||
        COALESCE(s.ENCOUNTER,'') || '|' ||
        COALESCE(s.CODE,''))::varchar(64)
FROM source.allergies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 6. ls_phan_ung — Phản ứng dị ứng (unpivot REACTION1 + REACTION2)
-- ============================================================
TRUNCATE stg.ls_phan_ung CASCADE;

-- REACTION1
INSERT INTO stg.ls_phan_ung (du_id, ten_phan_ung, mo_ta_phan_ung, muc_do)
SELECT
    d.du_id,
    NULLIF(s.REACTION1, ''),
    NULLIF(s.DESCRIPTION1, ''),
    NULLIF(s.SEVERITY1, '')
FROM source.allergies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
JOIN stg.ls_di_ung d ON d.hash_nguon = md5(COALESCE(s.START,'') || '|' ||
        COALESCE(s.PATIENT,'') || '|' ||
        COALESCE(s.ENCOUNTER,'') || '|' ||
        COALESCE(s.CODE,''))::varchar(64)
WHERE NULLIF(s.REACTION1, '') IS NOT NULL;

-- REACTION2
INSERT INTO stg.ls_phan_ung (du_id, ten_phan_ung, mo_ta_phan_ung, muc_do)
SELECT
    d.du_id,
    NULLIF(s.REACTION2, ''),
    NULLIF(s.DESCRIPTION2, ''),
    NULLIF(s.SEVERITY2, '')
FROM source.allergies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
JOIN stg.ls_di_ung d ON d.hash_nguon = md5(COALESCE(s.START,'') || '|' ||
        COALESCE(s.PATIENT,'') || '|' ||
        COALESCE(s.ENCOUNTER,'') || '|' ||
        COALESCE(s.CODE,''))::varchar(64)
WHERE NULLIF(s.REACTION2, '') IS NOT NULL;

-- ============================================================
-- 7. ls_ke_hoach_cs — Kế hoạch chăm sóc (từ careplans.csv)
-- ============================================================
TRUNCATE stg.ls_ke_hoach_cs CASCADE;

INSERT INTO stg.ls_ke_hoach_cs (
    khcs_id, benh_nhan_id, luot_kham_id, kn_ke_hoach_id,
    ngay_bat_dau, ngay_ket_thuc, kn_ly_do_id
)
SELECT
    NULLIF(s.Id, '')::uuid,
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c_plan.concept_id,
    NULLIF(s.START, '')::date,
    NULLIF(s.STOP, '')::date,
    c_reason.concept_id
FROM source.careplans s
JOIN stg.dm_code_system cs_sn ON cs_sn.system_code = 'SNOMED'
JOIN stg.dm_concept c_plan ON c_plan.code_system_id = cs_sn.code_system_id
                            AND c_plan.concept_code = NULLIF(s.CODE, '')
LEFT JOIN stg.dm_code_system cs_rs ON cs_rs.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c_reason ON c_reason.code_system_id = cs_rs.code_system_id
                                   AND c_reason.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.Id, '') IS NOT NULL;

-- ============================================================
-- 8. ls_tiem_chung — Tiêm chủng (từ immunizations.csv)
-- ============================================================
TRUNCATE stg.ls_tiem_chung CASCADE;

INSERT INTO stg.ls_tiem_chung (
    benh_nhan_id, luot_kham_id, kn_vaccine_id,
    thoi_diem_tiem, chi_phi_co_ban
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.DATE, '')::timestamptz,
    NULLIF(s.BASE_COST, '')::numeric
FROM source.immunizations s
JOIN stg.dm_code_system cs ON cs.system_code = 'CVX'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 9. ls_thiet_bi_cay — Thiết bị cấy ghép (từ devices.csv)
-- ============================================================
TRUNCATE stg.ls_thiet_bi_cay CASCADE;

INSERT INTO stg.ls_thiet_bi_cay (
    benh_nhan_id, luot_kham_id, kn_tb_id,
    thoi_diem_cay, thoi_diem_go, ma_udi
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.START, '')::timestamptz,
    NULLIF(s.STOP, '')::timestamptz,
    NULLIF(s.UDI, '')
FROM source.devices s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- 10. ls_vat_tu — Vật tư y tế (từ supplies.csv)
-- ============================================================
TRUNCATE stg.ls_vat_tu CASCADE;

INSERT INTO stg.ls_vat_tu (
    benh_nhan_id, luot_kham_id, kn_vt_id,
    ngay_su_dung, so_luong
)
SELECT
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    c.concept_id,
    NULLIF(s.DATE, '')::date,
    NULLIF(s.QUANTITY, '')::int
FROM source.supplies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id
                       AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.PATIENT, '') IS NOT NULL;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'ls_chan_doan'     AS bang, COUNT(*) AS so_dong FROM stg.ls_chan_doan
UNION ALL
SELECT 'ls_don_thuoc',     COUNT(*) FROM stg.ls_don_thuoc
UNION ALL
SELECT 'ls_xet_nghiem',    COUNT(*) FROM stg.ls_xet_nghiem
UNION ALL
SELECT 'ls_thu_thuat',     COUNT(*) FROM stg.ls_thu_thuat
UNION ALL
SELECT 'ls_di_ung',        COUNT(*) FROM stg.ls_di_ung
UNION ALL
SELECT 'ls_phan_ung',      COUNT(*) FROM stg.ls_phan_ung
UNION ALL
SELECT 'ls_ke_hoach_cs',   COUNT(*) FROM stg.ls_ke_hoach_cs
UNION ALL
SELECT 'ls_tiem_chung',    COUNT(*) FROM stg.ls_tiem_chung
UNION ALL
SELECT 'ls_thiet_bi_cay',  COUNT(*) FROM stg.ls_thiet_bi_cay
UNION ALL
SELECT 'ls_vat_tu',        COUNT(*) FROM stg.ls_vat_tu
ORDER BY bang;

COMMIT;
