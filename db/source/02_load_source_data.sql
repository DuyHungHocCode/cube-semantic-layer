-- ============================================================
-- 02_load_source_data.sql
-- Load CSV files into source.* tables using \copy
-- ============================================================
-- PREREQUISITE: Run 01_create_source_tables.sql first.
-- CSV files are in ./csv/ directory, mounted at /csv in container.
--
-- Usage (run via docker exec inside container):
--   docker exec -i synthea-postgres psql -U synthea -d synthea -f /db/source/02_load_source_data.sql
--   OR via make: make load-source
--
-- NOTE: \copy reads from the container filesystem (/csv/).
--       SQL COPY can also be used: COPY ... FROM '/csv/...' CSV HEADER;
-- ============================================================

-- Uncomment TRUNCATE lines below for full reload. Keep commented for append mode.

-- 1. patients (1,164 rows)
-- TRUNCATE TABLE source.patients;
\copy source.patients(Id, BIRTHDATE, DEATHDATE, SSN, DRIVERS, PASSPORT, PREFIX, FIRST, LAST, SUFFIX, MAIDEN, MARITAL, RACE, ETHNICITY, GENDER, BIRTHPLACE, ADDRESS, CITY, STATE, COUNTY, ZIP, LAT, LON, HEALTHCARE_EXPENSES, HEALTHCARE_COVERAGE) FROM '/csv/patients.csv' CSV HEADER;

-- 2. encounters
-- TRUNCATE TABLE source.encounters;
\copy source.encounters(Id, START, STOP, PATIENT, ORGANIZATION, PROVIDER, PAYER, ENCOUNTERCLASS, CODE, DESCRIPTION, BASE_ENCOUNTER_COST, TOTAL_CLAIM_COST, PAYER_COVERAGE, REASONCODE, REASONDESCRIPTION) FROM '/csv/encounters.csv' CSV HEADER;

-- 3. conditions
-- TRUNCATE TABLE source.conditions;
\copy source.conditions(START, STOP, PATIENT, ENCOUNTER, CODE, DESCRIPTION) FROM '/csv/conditions.csv' CSV HEADER;

-- 4. medications
-- TRUNCATE TABLE source.medications;
\copy source.medications(START, STOP, PATIENT, PAYER, ENCOUNTER, CODE, DESCRIPTION, BASE_COST, PAYER_COVERAGE, DISPENSES, TOTALCOST, REASONCODE, REASONDESCRIPTION) FROM '/csv/medications.csv' CSV HEADER;

-- 5. observations
-- TRUNCATE TABLE source.observations;
\copy source.observations(DATE, PATIENT, ENCOUNTER, CATEGORY, CODE, DESCRIPTION, VALUE, UNITS, TYPE) FROM '/csv/observations.csv' CSV HEADER;

-- 6. procedures
-- TRUNCATE TABLE source.procedures;
\copy source.procedures(START, STOP, PATIENT, ENCOUNTER, CODE, DESCRIPTION, BASE_COST, REASONCODE, REASONDESCRIPTION) FROM '/csv/procedures.csv' CSV HEADER;

-- 7. claims
-- TRUNCATE TABLE source.claims;
\copy source.claims(Id, PATIENTID, PROVIDERID, PRIMARYPATIENTINSURANCEID, SECONDARYPATIENTINSURANCEID, DEPARTMENTID, PATIENTDEPARTMENTID, DIAGNOSIS1, DIAGNOSIS2, DIAGNOSIS3, DIAGNOSIS4, DIAGNOSIS5, DIAGNOSIS6, DIAGNOSIS7, DIAGNOSIS8, REFERRINGPROVIDERID, APPOINTMENTID, CURRENTILLNESSDATE, SERVICEDATE, SUPERVISINGPROVIDERID, STATUS1, STATUS2, STATUSP, OUTSTANDING1, OUTSTANDING2, OUTSTANDINGP, LASTBILLEDDATE1, LASTBILLEDDATE2, LASTBILLEDDATEP, HEALTHCARECLAIMTYPEID1, HEALTHCARECLAIMTYPEID2) FROM '/csv/claims.csv' CSV HEADER;

-- 8. claims_transactions
-- TRUNCATE TABLE source.claims_transactions;
\copy source.claims_transactions(ID, CLAIMID, CHARGEID, PATIENTID, TYPE, AMOUNT, METHOD, FROMDATE, TODATE, PLACEOFSERVICE, PROCEDURECODE, MODIFIER1, MODIFIER2, DIAGNOSISREF1, DIAGNOSISREF2, DIAGNOSISREF3, DIAGNOSISREF4, UNITS, DEPARTMENTID, NOTES, UNITAMOUNT, TRANSFEROUTID, TRANSFERTYPE, PAYMENTS, ADJUSTMENTS, TRANSFERS, OUTSTANDING, APPOINTMENTID, LINENOTE, PATIENTINSURANCEID, FEESCHEDULEID, PROVIDERID, SUPERVISINGPROVIDERID) FROM '/csv/claims_transactions.csv' CSV HEADER;

-- 9. organizations
-- TRUNCATE TABLE source.organizations;
\copy source.organizations(Id, NAME, ADDRESS, CITY, STATE, ZIP, LAT, LON, PHONE, REVENUE, UTILIZATION) FROM '/csv/organizations.csv' CSV HEADER;

-- 10. providers
-- TRUNCATE TABLE source.providers;
\copy source.providers(Id, ORGANIZATION, NAME, GENDER, SPECIALITY, ADDRESS, CITY, STATE, ZIP, LAT, LON, UTILIZATION) FROM '/csv/providers.csv' CSV HEADER;

-- 11. payers
-- TRUNCATE TABLE source.payers;
\copy source.payers(Id, NAME, ADDRESS, CITY, STATE_HEADQUARTERED, ZIP, PHONE, AMOUNT_COVERED, AMOUNT_UNCOVERED, REVENUE, COVERED_ENCOUNTERS, UNCOVERED_ENCOUNTERS, COVERED_MEDICATIONS, UNCOVERED_MEDICATIONS, COVERED_PROCEDURES, UNCOVERED_PROCEDURES, COVERED_IMMUNIZATIONS, UNCOVERED_IMMUNIZATIONS, UNIQUE_CUSTOMERS, QOLS_AVG, MEMBER_MONTHS) FROM '/csv/payers.csv' CSV HEADER;

-- 12. payer_transitions
-- TRUNCATE TABLE source.payer_transitions;
\copy source.payer_transitions(PATIENT, MEMBERID, START_YEAR, END_YEAR, PAYER, SECONDARY_PAYER, OWNERSHIP, OWNERNAME) FROM '/csv/payer_transitions.csv' CSV HEADER;

-- 13. allergies
-- TRUNCATE TABLE source.allergies;
\copy source.allergies(START, STOP, PATIENT, ENCOUNTER, CODE, SYSTEM, DESCRIPTION, TYPE, CATEGORY, REACTION1, DESCRIPTION1, SEVERITY1, REACTION2, DESCRIPTION2, SEVERITY2) FROM '/csv/allergies.csv' CSV HEADER;

-- 14. careplans
-- TRUNCATE TABLE source.careplans;
\copy source.careplans(Id, START, STOP, PATIENT, ENCOUNTER, CODE, DESCRIPTION, REASONCODE, REASONDESCRIPTION) FROM '/csv/careplans.csv' CSV HEADER;

-- 15. immunizations
-- TRUNCATE TABLE source.immunizations;
\copy source.immunizations(DATE, PATIENT, ENCOUNTER, CODE, DESCRIPTION, BASE_COST) FROM '/csv/immunizations.csv' CSV HEADER;

-- 16. devices
-- TRUNCATE TABLE source.devices;
\copy source.devices(START, STOP, PATIENT, ENCOUNTER, CODE, DESCRIPTION, UDI) FROM '/csv/devices.csv' CSV HEADER;

-- 17. imaging_studies
-- TRUNCATE TABLE source.imaging_studies;
\copy source.imaging_studies(Id, DATE, PATIENT, ENCOUNTER, SERIES_UID, BODYSITE_CODE, BODYSITE_DESCRIPTION, MODALITY_CODE, MODALITY_DESCRIPTION, INSTANCE_UID, SOP_CODE, SOP_DESCRIPTION, PROCEDURE_CODE) FROM '/csv/imaging_studies.csv' CSV HEADER;

-- 18. supplies
-- TRUNCATE TABLE source.supplies;
\copy source.supplies(DATE, PATIENT, ENCOUNTER, CODE, DESCRIPTION, QUANTITY) FROM '/csv/supplies.csv' CSV HEADER;

-- ============================================================
-- Verification — check row counts
-- ============================================================
SELECT 'patients'             AS table_name, COUNT(*) FROM source.patients
UNION ALL
SELECT 'encounters',           COUNT(*) FROM source.encounters
UNION ALL
SELECT 'conditions',           COUNT(*) FROM source.conditions
UNION ALL
SELECT 'medications',          COUNT(*) FROM source.medications
UNION ALL
SELECT 'observations',         COUNT(*) FROM source.observations
UNION ALL
SELECT 'procedures',           COUNT(*) FROM source.procedures
UNION ALL
SELECT 'claims',               COUNT(*) FROM source.claims
UNION ALL
SELECT 'claims_transactions',  COUNT(*) FROM source.claims_transactions
UNION ALL
SELECT 'organizations',        COUNT(*) FROM source.organizations
UNION ALL
SELECT 'providers',            COUNT(*) FROM source.providers
UNION ALL
SELECT 'payers',               COUNT(*) FROM source.payers
UNION ALL
SELECT 'payer_transitions',    COUNT(*) FROM source.payer_transitions
UNION ALL
SELECT 'allergies',            COUNT(*) FROM source.allergies
UNION ALL
SELECT 'careplans',            COUNT(*) FROM source.careplans
UNION ALL
SELECT 'immunizations',        COUNT(*) FROM source.immunizations
UNION ALL
SELECT 'devices',              COUNT(*) FROM source.devices
UNION ALL
SELECT 'imaging_studies',      COUNT(*) FROM source.imaging_studies
UNION ALL
SELECT 'supplies',             COUNT(*) FROM source.supplies
ORDER BY table_name;
