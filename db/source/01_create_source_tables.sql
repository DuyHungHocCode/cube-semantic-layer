-- ============================================================
-- 01_create_source_tables.sql
-- Synthea-Cube-Analytics — Create Source Tables (18 tables)
-- ============================================================
-- Schema: source
-- Convention: Table name = CSV file name (lowercased)
--             Column names = CSV header (PascalCase), all TEXT
--             + _loaded_at TIMESTAMP DEFAULT NOW()
--             + _source_file VARCHAR(255)
--
-- Usage:
--   psql -U synthea -d synthea -f db/source/01_create_source_tables.sql
-- ============================================================

-- ============================================================
-- 1. patients — Bệnh nhân (hub table)
-- ============================================================
DROP TABLE IF EXISTS source.patients CASCADE;
CREATE TABLE source.patients (
    Id                     TEXT,
    BIRTHDATE              TEXT,
    DEATHDATE              TEXT,
    SSN                    TEXT,
    DRIVERS                TEXT,
    PASSPORT               TEXT,
    PREFIX                 TEXT,
    FIRST                  TEXT,
    LAST                   TEXT,
    SUFFIX                 TEXT,
    MAIDEN                 TEXT,
    MARITAL                TEXT,
    RACE                   TEXT,
    ETHNICITY              TEXT,
    GENDER                 TEXT,
    BIRTHPLACE             TEXT,
    ADDRESS                TEXT,
    CITY                   TEXT,
    STATE                  TEXT,
    COUNTY                 TEXT,
    ZIP                    TEXT,
    LAT                    TEXT,
    LON                    TEXT,
    HEALTHCARE_EXPENSES    TEXT,
    HEALTHCARE_COVERAGE    TEXT,
    _loaded_at             TIMESTAMP DEFAULT NOW(),
    _source_file           VARCHAR(255)
);
COMMENT ON TABLE source.patients IS 'Raw patient data from patients.csv — hub table of the entire model';

-- ============================================================
-- 2. encounters — Lượt khám (core fact)
-- ============================================================
DROP TABLE IF EXISTS source.encounters CASCADE;
CREATE TABLE source.encounters (
    Id                    TEXT,
    START                 TEXT,
    STOP                  TEXT,
    PATIENT               TEXT,
    ORGANIZATION          TEXT,
    PROVIDER              TEXT,
    PAYER                 TEXT,
    ENCOUNTERCLASS        TEXT,
    CODE                  TEXT,
    DESCRIPTION           TEXT,
    BASE_ENCOUNTER_COST   TEXT,
    TOTAL_CLAIM_COST      TEXT,
    PAYER_COVERAGE        TEXT,
    REASONCODE            TEXT,
    REASONDESCRIPTION     TEXT,
    _loaded_at            TIMESTAMP DEFAULT NOW(),
    _source_file          VARCHAR(255)
);
COMMENT ON TABLE source.encounters IS 'Raw encounter data from encounters.csv — central event table';

-- ============================================================
-- 3. conditions — Chẩn đoán
-- ============================================================
DROP TABLE IF EXISTS source.conditions CASCADE;
CREATE TABLE source.conditions (
    START         TEXT,
    STOP          TEXT,
    PATIENT       TEXT,
    ENCOUNTER     TEXT,
    CODE          TEXT,
    DESCRIPTION   TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.conditions IS 'Raw condition/diagnosis data from conditions.csv (SNOMED CT codes)';

-- ============================================================
-- 4. medications — Thuốc
-- ============================================================
DROP TABLE IF EXISTS source.medications CASCADE;
CREATE TABLE source.medications (
    START               TEXT,
    STOP                TEXT,
    PATIENT             TEXT,
    PAYER               TEXT,
    ENCOUNTER           TEXT,
    CODE                TEXT,
    DESCRIPTION         TEXT,
    BASE_COST           TEXT,
    PAYER_COVERAGE      TEXT,
    DISPENSES           TEXT,
    TOTALCOST           TEXT,
    REASONCODE          TEXT,
    REASONDESCRIPTION   TEXT,
    _loaded_at          TIMESTAMP DEFAULT NOW(),
    _source_file        VARCHAR(255)
);
COMMENT ON TABLE source.medications IS 'Raw medication/prescription data from medications.csv (RxNorm codes)';

-- ============================================================
-- 5. observations — Xét nghiệm & chỉ số (largest table)
-- ============================================================
DROP TABLE IF EXISTS source.observations CASCADE;
CREATE TABLE source.observations (
    DATE          TEXT,
    PATIENT       TEXT,
    ENCOUNTER     TEXT,
    CATEGORY      TEXT,
    CODE          TEXT,
    DESCRIPTION   TEXT,
    VALUE         TEXT,
    UNITS         TEXT,
    TYPE          TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.observations IS 'Raw observation/lab/vital data from observations.csv (LOINC codes)';

-- ============================================================
-- 6. procedures — Thủ thuật
-- ============================================================
DROP TABLE IF EXISTS source.procedures CASCADE;
CREATE TABLE source.procedures (
    START               TEXT,
    STOP                TEXT,
    PATIENT             TEXT,
    ENCOUNTER           TEXT,
    CODE                TEXT,
    DESCRIPTION         TEXT,
    BASE_COST           TEXT,
    REASONCODE          TEXT,
    REASONDESCRIPTION   TEXT,
    _loaded_at          TIMESTAMP DEFAULT NOW(),
    _source_file        VARCHAR(255)
);
COMMENT ON TABLE source.procedures IS 'Raw procedure data from procedures.csv (SNOMED CT codes)';

-- ============================================================
-- 7. claims — Yêu cầu thanh toán bảo hiểm
-- ============================================================
DROP TABLE IF EXISTS source.claims CASCADE;
CREATE TABLE source.claims (
    Id                              TEXT,
    PATIENTID                       TEXT,
    PROVIDERID                      TEXT,
    PRIMARYPATIENTINSURANCEID       TEXT,
    SECONDARYPATIENTINSURANCEID     TEXT,
    DEPARTMENTID                    TEXT,
    PATIENTDEPARTMENTID             TEXT,
    DIAGNOSIS1                      TEXT,
    DIAGNOSIS2                      TEXT,
    DIAGNOSIS3                      TEXT,
    DIAGNOSIS4                      TEXT,
    DIAGNOSIS5                      TEXT,
    DIAGNOSIS6                      TEXT,
    DIAGNOSIS7                      TEXT,
    DIAGNOSIS8                      TEXT,
    REFERRINGPROVIDERID             TEXT,
    APPOINTMENTID                   TEXT,
    CURRENTILLNESSDATE              TEXT,
    SERVICEDATE                     TEXT,
    SUPERVISINGPROVIDERID           TEXT,
    STATUS1                         TEXT,
    STATUS2                         TEXT,
    STATUSP                         TEXT,
    OUTSTANDING1                    TEXT,
    OUTSTANDING2                    TEXT,
    OUTSTANDINGP                    TEXT,
    LASTBILLEDDATE1                 TEXT,
    LASTBILLEDDATE2                 TEXT,
    LASTBILLEDDATEP                 TEXT,
    HEALTHCARECLAIMTYPEID1          TEXT,
    HEALTHCARECLAIMTYPEID2          TEXT,
    _loaded_at                      TIMESTAMP DEFAULT NOW(),
    _source_file                    VARCHAR(255)
);
COMMENT ON TABLE source.claims IS 'Raw claim/insurance data from claims.csv';

-- ============================================================
-- 8. claims_transactions — Giao dịch claim chi tiết
-- ============================================================
DROP TABLE IF EXISTS source.claims_transactions CASCADE;
CREATE TABLE source.claims_transactions (
    ID                      TEXT,
    CLAIMID                 TEXT,
    CHARGEID                TEXT,
    PATIENTID               TEXT,
    TYPE                    TEXT,
    AMOUNT                  TEXT,
    METHOD                  TEXT,
    FROMDATE                TEXT,
    TODATE                  TEXT,
    PLACEOFSERVICE          TEXT,
    PROCEDURECODE           TEXT,
    MODIFIER1               TEXT,
    MODIFIER2               TEXT,
    DIAGNOSISREF1           TEXT,
    DIAGNOSISREF2           TEXT,
    DIAGNOSISREF3           TEXT,
    DIAGNOSISREF4           TEXT,
    UNITS                   TEXT,
    DEPARTMENTID            TEXT,
    NOTES                   TEXT,
    UNITAMOUNT              TEXT,
    TRANSFEROUTID           TEXT,
    TRANSFERTYPE            TEXT,
    PAYMENTS                TEXT,
    ADJUSTMENTS             TEXT,
    TRANSFERS               TEXT,
    OUTSTANDING             TEXT,
    APPOINTMENTID           TEXT,
    LINENOTE                TEXT,
    PATIENTINSURANCEID      TEXT,
    FEESCHEDULEID           TEXT,
    PROVIDERID              TEXT,
    SUPERVISINGPROVIDERID   TEXT,
    _loaded_at              TIMESTAMP DEFAULT NOW(),
    _source_file            VARCHAR(255)
);
COMMENT ON TABLE source.claims_transactions IS 'Raw claim transaction line items from claims_transactions.csv';

-- ============================================================
-- 9. organizations — Cơ sở y tế
-- ============================================================
DROP TABLE IF EXISTS source.organizations CASCADE;
CREATE TABLE source.organizations (
    Id            TEXT,
    NAME          TEXT,
    ADDRESS       TEXT,
    CITY          TEXT,
    STATE         TEXT,
    ZIP           TEXT,
    LAT           TEXT,
    LON           TEXT,
    PHONE         TEXT,
    REVENUE       TEXT,
    UTILIZATION   TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.organizations IS 'Raw organization/hospital data from organizations.csv';

-- ============================================================
-- 10. providers — Bác sĩ / nhân viên y tế
-- ============================================================
DROP TABLE IF EXISTS source.providers CASCADE;
CREATE TABLE source.providers (
    Id            TEXT,
    ORGANIZATION  TEXT,
    NAME          TEXT,
    GENDER        TEXT,
    SPECIALITY    TEXT,
    ADDRESS       TEXT,
    CITY          TEXT,
    STATE         TEXT,
    ZIP           TEXT,
    LAT           TEXT,
    LON           TEXT,
    UTILIZATION   TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.providers IS 'Raw provider/clinician data from providers.csv';

-- ============================================================
-- 11. payers — Đơn vị bảo hiểm
-- ============================================================
DROP TABLE IF EXISTS source.payers CASCADE;
CREATE TABLE source.payers (
    Id                        TEXT,
    NAME                      TEXT,
    ADDRESS                   TEXT,
    CITY                      TEXT,
    STATE_HEADQUARTERED       TEXT,
    ZIP                       TEXT,
    PHONE                     TEXT,
    AMOUNT_COVERED            TEXT,
    AMOUNT_UNCOVERED          TEXT,
    REVENUE                   TEXT,
    COVERED_ENCOUNTERS        TEXT,
    UNCOVERED_ENCOUNTERS      TEXT,
    COVERED_MEDICATIONS       TEXT,
    UNCOVERED_MEDICATIONS     TEXT,
    COVERED_PROCEDURES        TEXT,
    UNCOVERED_PROCEDURES      TEXT,
    COVERED_IMMUNIZATIONS     TEXT,
    UNCOVERED_IMMUNIZATIONS   TEXT,
    UNIQUE_CUSTOMERS          TEXT,
    QOLS_AVG                  TEXT,
    MEMBER_MONTHS             TEXT,
    _loaded_at                TIMESTAMP DEFAULT NOW(),
    _source_file              VARCHAR(255)
);
COMMENT ON TABLE source.payers IS 'Raw payer/insurance data from payers.csv (11 payers)';

-- ============================================================
-- 12. payer_transitions — Lịch sử bảo hiểm
-- ============================================================
DROP TABLE IF EXISTS source.payer_transitions CASCADE;
CREATE TABLE source.payer_transitions (
    PATIENT           TEXT,
    MEMBERID          TEXT,
    START_YEAR        TEXT,
    END_YEAR          TEXT,
    PAYER             TEXT,
    SECONDARY_PAYER   TEXT,
    OWNERSHIP         TEXT,
    OWNERNAME         TEXT,
    _loaded_at        TIMESTAMP DEFAULT NOW(),
    _source_file      VARCHAR(255)
);
COMMENT ON TABLE source.payer_transitions IS 'Raw payer transition history from payer_transitions.csv';

-- ============================================================
-- 13. allergies — Dị ứng
-- ============================================================
DROP TABLE IF EXISTS source.allergies CASCADE;
CREATE TABLE source.allergies (
    START           TEXT,
    STOP            TEXT,
    PATIENT         TEXT,
    ENCOUNTER       TEXT,
    CODE            TEXT,
    SYSTEM          TEXT,
    DESCRIPTION     TEXT,
    TYPE            TEXT,
    CATEGORY        TEXT,
    REACTION1       TEXT,
    DESCRIPTION1    TEXT,
    SEVERITY1       TEXT,
    REACTION2       TEXT,
    DESCRIPTION2    TEXT,
    SEVERITY2       TEXT,
    _loaded_at      TIMESTAMP DEFAULT NOW(),
    _source_file    VARCHAR(255)
);
COMMENT ON TABLE source.allergies IS 'Raw allergy data from allergies.csv (SNOMED CT codes)';

-- ============================================================
-- 14. careplans — Kế hoạch chăm sóc
-- ============================================================
DROP TABLE IF EXISTS source.careplans CASCADE;
CREATE TABLE source.careplans (
    Id                  TEXT,
    START               TEXT,
    STOP                TEXT,
    PATIENT             TEXT,
    ENCOUNTER           TEXT,
    CODE                TEXT,
    DESCRIPTION         TEXT,
    REASONCODE          TEXT,
    REASONDESCRIPTION   TEXT,
    _loaded_at          TIMESTAMP DEFAULT NOW(),
    _source_file        VARCHAR(255)
);
COMMENT ON TABLE source.careplans IS 'Raw care plan data from careplans.csv (SNOMED CT codes)';

-- ============================================================
-- 15. immunizations — Tiêm chủng
-- ============================================================
DROP TABLE IF EXISTS source.immunizations CASCADE;
CREATE TABLE source.immunizations (
    DATE          TEXT,
    PATIENT       TEXT,
    ENCOUNTER     TEXT,
    CODE          TEXT,
    DESCRIPTION   TEXT,
    BASE_COST     TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.immunizations IS 'Raw immunization/vaccine data from immunizations.csv (CVX codes)';

-- ============================================================
-- 16. devices — Thiết bị y tế cấy ghép
-- ============================================================
DROP TABLE IF EXISTS source.devices CASCADE;
CREATE TABLE source.devices (
    START         TEXT,
    STOP          TEXT,
    PATIENT       TEXT,
    ENCOUNTER     TEXT,
    CODE          TEXT,
    DESCRIPTION   TEXT,
    UDI           TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.devices IS 'Raw medical device data from devices.csv (SNOMED CT + UDI)';

-- ============================================================
-- 17. imaging_studies — Chẩn đoán hình ảnh
-- ============================================================
DROP TABLE IF EXISTS source.imaging_studies CASCADE;
CREATE TABLE source.imaging_studies (
    Id                    TEXT,
    DATE                  TEXT,
    PATIENT               TEXT,
    ENCOUNTER             TEXT,
    SERIES_UID            TEXT,
    BODYSITE_CODE         TEXT,
    BODYSITE_DESCRIPTION  TEXT,
    MODALITY_CODE         TEXT,
    MODALITY_DESCRIPTION  TEXT,
    INSTANCE_UID          TEXT,
    SOP_CODE              TEXT,
    SOP_DESCRIPTION       TEXT,
    PROCEDURE_CODE        TEXT,
    _loaded_at            TIMESTAMP DEFAULT NOW(),
    _source_file          VARCHAR(255)
);
COMMENT ON TABLE source.imaging_studies IS 'Raw imaging study data from imaging_studies.csv (DICOM)';

-- ============================================================
-- 18. supplies — Vật tư y tế
-- ============================================================
DROP TABLE IF EXISTS source.supplies CASCADE;
CREATE TABLE source.supplies (
    DATE          TEXT,
    PATIENT       TEXT,
    ENCOUNTER     TEXT,
    CODE          TEXT,
    DESCRIPTION   TEXT,
    QUANTITY      TEXT,
    _loaded_at    TIMESTAMP DEFAULT NOW(),
    _source_file  VARCHAR(255)
);
COMMENT ON TABLE source.supplies IS 'Raw medical supply data from supplies.csv (SNOMED CT codes)';

-- ============================================================
-- Verification
-- ============================================================
-- SELECT tablename FROM pg_tables WHERE schemaname = 'source' ORDER BY tablename;
-- Expected: 18 tables
