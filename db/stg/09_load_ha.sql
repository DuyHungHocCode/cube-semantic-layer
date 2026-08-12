-- ============================================================
-- 09_load_ha.sql
-- Synthea-Cube-Analytics — Load Hình Ảnh (ha_*) Tables
-- ============================================================
-- Data flow: source.imaging_studies → stg.ha_phien_chup + stg.ha_anh
-- Prerequisite: 04_load_dm.sql + 05_load_nt.sql đã chạy
-- Usage:
--   psql -U synthea -d synthea -f db/stg/09_load_ha.sql
-- ============================================================

BEGIN;

-- ============================================================
-- 1. ha_phien_chup — Phiên chụp (1 dòng / study, DISTINCT)
-- ============================================================
TRUNCATE stg.ha_phien_chup CASCADE;

INSERT INTO stg.ha_phien_chup (
    phien_chup_id, benh_nhan_id, luot_kham_id,
    thoi_diem_thuc_hien, ma_uid_series,
    kn_vi_tri_id, phuong_thuc, kn_thu_thuat_id
)
SELECT DISTINCT
    NULLIF(s.Id, '')::uuid,
    NULLIF(s.PATIENT, '')::uuid,
    NULLIF(s.ENCOUNTER, '')::uuid,
    NULLIF(s.DATE, '')::timestamptz,
    NULLIF(s.SERIES_UID, ''),
    c_body.concept_id,
    NULLIF(s.MODALITY_CODE, ''),
    c_proc.concept_id
FROM source.imaging_studies s
LEFT JOIN stg.dm_code_system cs_sn ON cs_sn.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c_body ON c_body.code_system_id = cs_sn.code_system_id
                                 AND c_body.concept_code = NULLIF(s.BODYSITE_CODE, '')
LEFT JOIN stg.dm_code_system cs_sn2 ON cs_sn2.system_code = 'SNOMED'
LEFT JOIN stg.dm_concept c_proc ON c_proc.code_system_id = cs_sn2.code_system_id
                                 AND c_proc.concept_code = NULLIF(s.PROCEDURE_CODE, '')
WHERE NULLIF(s.Id, '') IS NOT NULL;

-- ============================================================
-- 2. ha_anh — Ảnh (1 dòng / instance trong raw)
-- ============================================================
TRUNCATE stg.ha_anh CASCADE;

INSERT INTO stg.ha_anh (phien_chup_id, ma_uid_anh, kn_sop_id)
SELECT
    pc.phien_chup_id,
    NULLIF(s.INSTANCE_UID, ''),
    c_sop.concept_id
FROM source.imaging_studies s
JOIN stg.ha_phien_chup pc ON pc.phien_chup_id = NULLIF(s.Id, '')::uuid
LEFT JOIN stg.dm_code_system cs_dcm ON cs_dcm.system_code = 'DICOM'
LEFT JOIN stg.dm_concept c_sop ON c_sop.code_system_id = cs_dcm.code_system_id
                                AND c_sop.concept_code = NULLIF(s.SOP_CODE, '')
WHERE NULLIF(s.Id, '') IS NOT NULL;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'ha_phien_chup' AS bang, COUNT(*) AS so_dong FROM stg.ha_phien_chup
UNION ALL
SELECT 'ha_anh',        COUNT(*) FROM stg.ha_anh
ORDER BY bang;

COMMIT;
