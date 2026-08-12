-- ============================================================
-- 04_load_dm.sql
-- Synthea-Cube-Analytics — Load Danh Mục (dm_*) Tables
-- ============================================================
-- Data flow: source.* → stg.dm_* (8 tables)
-- Prerequisite: 03_create_stg_tables.sql đã chạy
-- Usage:
--   psql -U synthea -d synthea -f db/stg/04_load_dm.sql
--   OR: make init-stg && make load-dm
-- ============================================================

BEGIN;

-- ============================================================
-- 1. dm_code_system — Seed hệ thống mã y khoa
-- ============================================================
TRUNCATE stg.dm_code_system CASCADE;

INSERT INTO stg.dm_code_system (system_code, ten_hethong, la_ben_ngoai, ten_nguon) VALUES
    ('SNOMED',    'SNOMED CT (Systematized Nomenclature of Medicine — Clinical Terms)', TRUE, 'synthea'),
    ('LOINC',     'LOINC (Logical Observation Identifiers Names and Codes)',             TRUE, 'synthea'),
    ('RxNorm',    'RxNorm (US-specific drug coding)',                                    TRUE, 'synthea'),
    ('CVX',       'CVX (Vaccines Administered)',                                        TRUE, 'synthea'),
    ('ICD10CM',   'ICD-10-CM (International Classification of Diseases, 10th Revision, Clinical Modification)', TRUE, 'synthea'),
    ('HCPCS',     'HCPCS (Healthcare Common Procedure Coding System)',                  TRUE, 'synthea'),
    ('DICOM',     'DICOM (Digital Imaging and Communications in Medicine)',             TRUE, 'synthea'),
    ('Unknown',   'Unknown / Unspecified Code System',                                  FALSE, 'synthea');

-- ============================================================
-- 2. dm_concept — Trích xuất tất cả mã từ source
-- ============================================================
TRUNCATE stg.dm_concept CASCADE;

-- 2a. SNOMED CT: conditions, procedures, allergies, careplans, devices, supplies
--     + encounters (CODE & REASONCODE), medications (REASONCODE), claims (DIAGNOSIS1..8)
INSERT INTO stg.dm_concept (code_system_id, concept_code, ten_chuan)
SELECT cs.code_system_id, d.code, d.description
FROM (
    -- conditions.CODE (mã chẩn đoán)
    SELECT DISTINCT NULLIF(CODE, '') AS code, NULLIF(DESCRIPTION, '') AS description
    FROM source.conditions
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- procedures.CODE (mã thủ thuật)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.procedures
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- allergies.CODE (tác nhân dị ứng)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.allergies
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- careplans.CODE (mã kế hoạch chăm sóc)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.careplans
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- careplans.REASONCODE (lý do kế hoạch)
    SELECT DISTINCT NULLIF(REASONCODE, ''), NULLIF(REASONDESCRIPTION, '')
    FROM source.careplans
    WHERE NULLIF(REASONCODE, '') IS NOT NULL

    UNION
    -- devices.CODE (mã thiết bị)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.devices
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- supplies.CODE (mã vật tư)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.supplies
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- encounters.CODE (mã loại encounter)
    SELECT DISTINCT NULLIF(CODE, ''), NULLIF(DESCRIPTION, '')
    FROM source.encounters
    WHERE NULLIF(CODE, '') IS NOT NULL

    UNION
    -- encounters.REASONCODE (lý do khám)
    SELECT DISTINCT NULLIF(REASONCODE, ''), NULLIF(REASONDESCRIPTION, '')
    FROM source.encounters
    WHERE NULLIF(REASONCODE, '') IS NOT NULL

    UNION
    -- medications.REASONCODE (lý do kê đơn)
    SELECT DISTINCT NULLIF(REASONCODE, ''), NULLIF(REASONDESCRIPTION, '')
    FROM source.medications
    WHERE NULLIF(REASONCODE, '') IS NOT NULL

    UNION
    -- procedures.REASONCODE (lý do thủ thuật)
    SELECT DISTINCT NULLIF(REASONCODE, ''), NULLIF(REASONDESCRIPTION, '')
    FROM source.procedures
    WHERE NULLIF(REASONCODE, '') IS NOT NULL

    UNION
    -- claims DIAGNOSIS1..8 (có thể là SNOMED hoặc ICD-10 — gán SNOMED trước, sẽ refine sau)
    SELECT DISTINCT NULLIF(DIAGNOSIS1, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS1, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS2, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS2, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS3, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS3, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS4, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS4, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS5, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS5, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS6, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS6, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS7, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS7, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(DIAGNOSIS8, ''), NULL
    FROM source.claims WHERE NULLIF(DIAGNOSIS8, '') IS NOT NULL

    UNION
    -- imaging_studies BODYSITE_CODE, PROCEDURE_CODE (SNOMED CT)
    SELECT DISTINCT NULLIF(BODYSITE_CODE, ''), NULLIF(BODYSITE_DESCRIPTION, '')
    FROM source.imaging_studies
    WHERE NULLIF(BODYSITE_CODE, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(PROCEDURE_CODE, ''), NULL
    FROM source.imaging_studies
    WHERE NULLIF(PROCEDURE_CODE, '') IS NOT NULL

    UNION
    -- claims_transactions PROCEDURECODE (có thể là SNOMED hoặc HCPCS)
    SELECT DISTINCT NULLIF(PROCEDURECODE, ''), NULLIF(NOTES, '')
    FROM source.claims_transactions
    WHERE NULLIF(PROCEDURECODE, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
ON CONFLICT (code_system_id, concept_code) DO NOTHING;

-- 2b. LOINC: observations
INSERT INTO stg.dm_concept (code_system_id, concept_code, ten_chuan)
SELECT cs.code_system_id, d.code, d.description
FROM (
    SELECT DISTINCT NULLIF(CODE, '') AS code, NULLIF(DESCRIPTION, '') AS description
    FROM source.observations
    WHERE NULLIF(CODE, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'LOINC'
ON CONFLICT (code_system_id, concept_code) DO NOTHING;

-- 2c. RxNorm: medications
INSERT INTO stg.dm_concept (code_system_id, concept_code, ten_chuan)
SELECT cs.code_system_id, d.code, d.description
FROM (
    SELECT DISTINCT NULLIF(CODE, '') AS code, NULLIF(DESCRIPTION, '') AS description
    FROM source.medications
    WHERE NULLIF(CODE, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'RxNorm'
ON CONFLICT (code_system_id, concept_code) DO NOTHING;

-- 2d. CVX: immunizations
INSERT INTO stg.dm_concept (code_system_id, concept_code, ten_chuan)
SELECT cs.code_system_id, d.code, d.description
FROM (
    SELECT DISTINCT NULLIF(CODE, '') AS code, NULLIF(DESCRIPTION, '') AS description
    FROM source.immunizations
    WHERE NULLIF(CODE, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'CVX'
ON CONFLICT (code_system_id, concept_code) DO NOTHING;

-- 2e. DICOM: imaging_studies SOP_CODE, MODALITY_CODE
INSERT INTO stg.dm_concept (code_system_id, concept_code, ten_chuan)
SELECT cs.code_system_id, d.code, d.description
FROM (
    SELECT DISTINCT NULLIF(SOP_CODE, '') AS code, NULLIF(SOP_DESCRIPTION, '') AS description
    FROM source.imaging_studies
    WHERE NULLIF(SOP_CODE, '') IS NOT NULL
    UNION
    SELECT DISTINCT NULLIF(MODALITY_CODE, ''), NULLIF(MODALITY_DESCRIPTION, '')
    FROM source.imaging_studies
    WHERE NULLIF(MODALITY_CODE, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'DICOM'
ON CONFLICT (code_system_id, concept_code) DO NOTHING;

-- ============================================================
-- 3. dm_concept_domain — Phân loại concept theo miền sử dụng
-- ============================================================
TRUNCATE stg.dm_concept_domain;

-- Ghi nhận domain cho từng loại mã dựa trên bảng nguồn
-- Lưu ý: không INSERT trùng (ON CONFLICT DO NOTHING)

-- domain = 'condition' — từ conditions.CODE
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'condition', 'unknown', 'source_description'
FROM source.conditions s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'procedure' — từ procedures.CODE
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'procedure', 'unknown', 'source_description'
FROM source.procedures s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'medication' — từ medications.CODE (RxNorm)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'medication', 'drug', 'source_description'
FROM source.medications s
JOIN stg.dm_code_system cs ON cs.system_code = 'RxNorm'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'observation' — từ observations.CODE (LOINC)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'observation', 'unknown', 'source_description'
FROM source.observations s
JOIN stg.dm_code_system cs ON cs.system_code = 'LOINC'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'vaccine' — từ immunizations.CODE (CVX)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'vaccine', 'vaccine', 'source_description'
FROM source.immunizations s
JOIN stg.dm_code_system cs ON cs.system_code = 'CVX'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'allergen' — từ allergies.CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'allergen', 'unknown', 'source_description'
FROM source.allergies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'care_plan' — từ careplans.CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'care_plan', 'unknown', 'source_description'
FROM source.careplans s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'medication_reason' — từ medications.REASONCODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'medication_reason', 'unknown', 'source_description'
FROM source.medications s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.REASONCODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'procedure_reason' — từ procedures.REASONCODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'procedure_reason', 'unknown', 'source_description'
FROM source.procedures s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.REASONCODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'encounter' — từ encounters.CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'encounter', 'unknown', 'source_description'
FROM source.encounters s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'encounter_reason' — từ encounters.REASONCODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'encounter_reason', 'unknown', 'source_description'
FROM source.encounters s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.REASONCODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'device' — từ devices.CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'device', 'unknown', 'source_description'
FROM source.devices s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'supply' — từ supplies.CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'supply', 'unknown', 'source_description'
FROM source.supplies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.CODE, '')
WHERE NULLIF(s.CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'imaging_body_site' — từ imaging_studies.BODYSITE_CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'imaging_body_site', 'unknown', 'source_description'
FROM source.imaging_studies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.BODYSITE_CODE, '')
WHERE NULLIF(s.BODYSITE_CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'imaging_procedure' — từ imaging_studies.PROCEDURE_CODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'imaging_procedure', 'unknown', 'source_description'
FROM source.imaging_studies s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.PROCEDURE_CODE, '')
WHERE NULLIF(s.PROCEDURE_CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'claim_diagnosis' — từ claims.DIAGNOSIS1..8 (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'claim_diagnosis', 'unknown', 'source_description'
FROM (
    SELECT NULLIF(DIAGNOSIS1, '') AS code FROM source.claims WHERE NULLIF(DIAGNOSIS1, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS2, '') FROM source.claims WHERE NULLIF(DIAGNOSIS2, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS3, '') FROM source.claims WHERE NULLIF(DIAGNOSIS3, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS4, '') FROM source.claims WHERE NULLIF(DIAGNOSIS4, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS5, '') FROM source.claims WHERE NULLIF(DIAGNOSIS5, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS6, '') FROM source.claims WHERE NULLIF(DIAGNOSIS6, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS7, '') FROM source.claims WHERE NULLIF(DIAGNOSIS7, '') IS NOT NULL
    UNION SELECT NULLIF(DIAGNOSIS8, '') FROM source.claims WHERE NULLIF(DIAGNOSIS8, '') IS NOT NULL
) d
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = d.code
ON CONFLICT DO NOTHING;

-- domain = 'billing_procedure' — từ claims_transactions.PROCEDURECODE (SNOMED)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'billing_procedure', 'unknown', 'source_description'
FROM source.claims_transactions s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.PROCEDURECODE, '')
WHERE NULLIF(s.PROCEDURECODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'dicom_sop' — từ imaging_studies.SOP_CODE (DICOM)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'dicom_sop', 'unknown', 'source_description'
FROM source.imaging_studies s
JOIN stg.dm_code_system cs ON cs.system_code = 'DICOM'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.SOP_CODE, '')
WHERE NULLIF(s.SOP_CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- domain = 'dicom_modality' — từ imaging_studies.MODALITY_CODE (DICOM)
INSERT INTO stg.dm_concept_domain (concept_id, domain_code, semantic_class, nguon_phan_loai)
SELECT DISTINCT c.concept_id, 'dicom_modality', 'unknown', 'source_description'
FROM source.imaging_studies s
JOIN stg.dm_code_system cs ON cs.system_code = 'DICOM'
JOIN stg.dm_concept c ON c.code_system_id = cs.code_system_id AND c.concept_code = NULLIF(s.MODALITY_CODE, '')
WHERE NULLIF(s.MODALITY_CODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

-- ============================================================
-- 4. dm_to_chuc — Tổ chức y tế (từ organizations.csv)
-- ============================================================
TRUNCATE stg.dm_to_chuc CASCADE;

INSERT INTO stg.dm_to_chuc (to_chuc_id, ten_to_chuc, dia_chi, thanh_pho, bang, ma_buu_dien, vi_do, kinh_do, so_dien_thoai, doanh_thu_bao_cao, so_luot_phuc_vu)
SELECT
    NULLIF(Id, '')::uuid,
    NULLIF(NAME, ''),
    NULLIF(ADDRESS, ''),
    NULLIF(CITY, ''),
    NULLIF(STATE, ''),
    NULLIF(ZIP, ''),
    NULLIF(LAT, '')::numeric,
    NULLIF(LON, '')::numeric,
    NULLIF(PHONE, ''),
    NULLIF(REVENUE, '')::numeric,
    NULLIF(UTILIZATION, '')::int
FROM source.organizations
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 5. dm_nhan_vien — Nhân viên y tế (từ providers.csv)
-- ============================================================
TRUNCATE stg.dm_nhan_vien CASCADE;

INSERT INTO stg.dm_nhan_vien (nhan_vien_id, to_chuc_id, ten_nhan_vien, gioi_tinh, chuyen_khoa, so_luot_phuc_vu)
SELECT
    NULLIF(Id, '')::uuid,
    CASE WHEN NULLIF(ORGANIZATION, '') IN ('0', NULL) THEN NULL
         ELSE NULLIF(ORGANIZATION, '')::uuid END,
    NULLIF(NAME, ''),
    NULLIF(GENDER, ''),
    NULLIF(SPECIALITY, ''),
    NULLIF(UTILIZATION, '')::int
FROM source.providers
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 6. dm_bao_hiem — Đơn vị bảo hiểm (từ payers.csv)
-- ============================================================
TRUNCATE stg.dm_bao_hiem CASCADE;

INSERT INTO stg.dm_bao_hiem (bh_id, ten_bao_hiem, loai_bh, bang_tru_so, tien_chi_tra_bc, doanh_thu_bc, so_kh_duy_nhat, so_thang_tv)
SELECT
    NULLIF(Id, '')::uuid,
    NULLIF(NAME, ''),
    CASE
        WHEN NAME IN ('Medicare', 'Medicaid', 'Dual Eligible') THEN 'government'
        WHEN NAME = 'NO_INSURANCE' THEN 'none'
        WHEN NAME IS NULL OR NAME = '' THEN 'unknown'
        ELSE 'commercial'
    END,
    NULLIF(STATE_HEADQUARTERED, ''),
    NULLIF(AMOUNT_COVERED, '')::numeric,
    NULLIF(REVENUE, '')::numeric,
    NULLIF(UNIQUE_CUSTOMERS, '')::int,
    NULLIF(MEMBER_MONTHS, '')::int
FROM source.payers
WHERE NULLIF(Id, '') IS NOT NULL;

-- ============================================================
-- 7. dm_khoa — Khoa/phòng (từ claims.DEPARTMENTID)
-- ============================================================
TRUNCATE stg.dm_khoa CASCADE;

INSERT INTO stg.dm_khoa (khoa_id, ten_khoa)
SELECT DISTINCT
    NULLIF(DEPARTMENTID, '')::int,
    'Khoa ' || NULLIF(DEPARTMENTID, '')
FROM source.claims
WHERE NULLIF(DEPARTMENTID, '') IS NOT NULL

UNION

SELECT DISTINCT
    NULLIF(PATIENTDEPARTMENTID, '')::int,
    'Khoa BN ' || NULLIF(PATIENTDEPARTMENTID, '')
FROM source.claims
WHERE NULLIF(PATIENTDEPARTMENTID, '') IS NOT NULL

UNION

SELECT DISTINCT
    NULLIF(DEPARTMENTID, '')::int,
    'Khoa ' || NULLIF(DEPARTMENTID, '')
FROM source.claims_transactions
WHERE NULLIF(DEPARTMENTID, '') IS NOT NULL

ON CONFLICT (khoa_id) DO NOTHING;

-- ============================================================
-- 8. dm_loai_claim — Loại claim (từ claims.HEALTHCARECLAIMTYPEID1/2)
-- ============================================================
TRUNCATE stg.dm_loai_claim CASCADE;

INSERT INTO stg.dm_loai_claim (loai_claim_id, ten_loai_claim)
SELECT DISTINCT
    NULLIF(HEALTHCARECLAIMTYPEID1, '')::int,
    CASE NULLIF(HEALTHCARECLAIMTYPEID1, '')::int
        WHEN 1 THEN 'Physician'
        WHEN 2 THEN 'Institutional/Professional'
        ELSE 'Type ' || NULLIF(HEALTHCARECLAIMTYPEID1, '')
    END
FROM source.claims
WHERE NULLIF(HEALTHCARECLAIMTYPEID1, '') IS NOT NULL

UNION

SELECT DISTINCT
    NULLIF(HEALTHCARECLAIMTYPEID2, '')::int,
    CASE NULLIF(HEALTHCARECLAIMTYPEID2, '')::int
        WHEN 1 THEN 'Physician'
        WHEN 2 THEN 'Institutional/Professional'
        ELSE 'Type ' || NULLIF(HEALTHCARECLAIMTYPEID2, '')
    END
FROM source.claims
WHERE NULLIF(HEALTHCARECLAIMTYPEID2, '') IS NOT NULL
  AND NULLIF(HEALTHCARECLAIMTYPEID2, '')::int != 0

ON CONFLICT (loai_claim_id) DO NOTHING;

-- ============================================================
-- Verification
-- ============================================================
SELECT 'dm_code_system'      AS bang, COUNT(*) AS so_dong FROM stg.dm_code_system
UNION ALL
SELECT 'dm_concept',          COUNT(*) FROM stg.dm_concept
UNION ALL
SELECT 'dm_concept_domain',   COUNT(*) FROM stg.dm_concept_domain
UNION ALL
SELECT 'dm_to_chuc',          COUNT(*) FROM stg.dm_to_chuc
UNION ALL
SELECT 'dm_nhan_vien',        COUNT(*) FROM stg.dm_nhan_vien
UNION ALL
SELECT 'dm_bao_hiem',         COUNT(*) FROM stg.dm_bao_hiem
UNION ALL
SELECT 'dm_khoa',             COUNT(*) FROM stg.dm_khoa
UNION ALL
SELECT 'dm_loai_claim',       COUNT(*) FROM stg.dm_loai_claim
ORDER BY bang;

COMMIT;
