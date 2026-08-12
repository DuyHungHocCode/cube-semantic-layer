-- ============================================================
-- 05_load_nt.sql
-- Synthea-Cube-Analytics — Load Nền Tảng (nt_*) Tables
-- ============================================================
-- Data flow: source.* → stg.nt_benh_nhan, stg.nt_luot_kham
-- Prerequisite: 04_load_dm.sql đã chạy (cần dm_concept, dm_code_system)
-- Usage:
--   psql -U synthea -d synthea -f db/stg/05_load_nt.sql
-- ============================================================

BEGIN;

-- ============================================================
-- 1. nt_benh_nhan — Bệnh nhân (từ patients.csv)
-- ============================================================
TRUNCATE stg.nt_benh_nhan CASCADE;

INSERT INTO stg.nt_benh_nhan (
    benh_nhan_id, ngay_sinh, ngay_mat,
    ho, ten, gioi_tinh, chung_toc_nguon, dan_toc, tinh_trang_hon_nhan,
    noi_sinh, dia_chi, thanh_pho, bang, quan_huyen, ma_buu_dien,
    vi_do, kinh_do, tong_chi_phi_yte, tong_tien_bh
)
SELECT
    NULLIF(Id, '')::uuid,
    NULLIF(BIRTHDATE, '')::date,
    NULLIF(DEATHDATE, '')::date,
    NULLIF(LAST, ''),
    NULLIF(FIRST, ''),
    NULLIF(GENDER, ''),
    NULLIF(RACE, ''),
    NULLIF(ETHNICITY, ''),
    NULLIF(MARITAL, ''),
    NULLIF(BIRTHPLACE, ''),
    NULLIF(ADDRESS, ''),
    NULLIF(CITY, ''),
    NULLIF(STATE, ''),
    NULLIF(COUNTY, ''),
    NULLIF(ZIP, ''),
    NULLIF(LAT, '')::numeric,
    NULLIF(LON, '')::numeric,
    NULLIF(HEALTHCARE_EXPENSES, '')::numeric,
    NULLIF(HEALTHCARE_COVERAGE, '')::numeric
FROM source.patients
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 2. nt_luot_kham — Lượt khám (từ encounters.csv)
-- ============================================================
TRUNCATE stg.nt_luot_kham CASCADE;

INSERT INTO stg.nt_luot_kham (
    luot_kham_id, benh_nhan_id, to_chuc_id, nhan_vien_id, bh_id,
    ma_loai_kham, kn_kham_id,
    thoi_diem_bat_dau, thoi_diem_ket_thuc,
    chi_phi_co_ban, tong_chi_phi_claim, tien_bh_chi_tra,
    kn_ly_do_id, mo_ta_ly_do
)
SELECT
    NULLIF(e.Id, '')::uuid,
    NULLIF(e.PATIENT, '')::uuid,
    CASE WHEN NULLIF(e.ORGANIZATION, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(e.ORGANIZATION, '')::uuid END,
    CASE WHEN NULLIF(e.PROVIDER, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(e.PROVIDER, '')::uuid END,
    CASE WHEN NULLIF(e.PAYER, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(e.PAYER, '')::uuid END,
    NULLIF(e.ENCOUNTERCLASS, ''),
    c_enc.concept_id,
    NULLIF(e.START, '')::timestamptz,
    NULLIF(e.STOP, '')::timestamptz,
    NULLIF(e.BASE_ENCOUNTER_COST, '')::numeric,
    NULLIF(e.TOTAL_CLAIM_COST, '')::numeric,
    NULLIF(e.PAYER_COVERAGE, '')::numeric,
    c_reason.concept_id,
    NULLIF(e.REASONDESCRIPTION, '')
FROM source.encounters e
LEFT JOIN stg.dm_code_system cs_enc   ON cs_enc.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept   c_enc     ON c_enc.code_system_id = cs_enc.code_system_id
                                      AND c_enc.concept_code = NULLIF(e.CODE, '')
LEFT JOIN stg.dm_code_system cs_reason ON cs_reason.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept   c_reason   ON c_reason.code_system_id = cs_reason.code_system_id
                                      AND c_reason.concept_code = NULLIF(e.REASONCODE, '')
WHERE NULLIF(e.Id, '') IS NOT NULL;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'nt_benh_nhan' AS bang, COUNT(*) AS so_dong FROM stg.nt_benh_nhan
UNION ALL
SELECT 'nt_luot_kham',  COUNT(*) FROM stg.nt_luot_kham
ORDER BY bang;

COMMIT;
