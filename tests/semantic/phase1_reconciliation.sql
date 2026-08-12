-- Expected total-level values for Cube phase-1 semantic reconciliation.
-- Run after product build and quality checks. Each row maps to one Cube member.

WITH encounter_types AS (
    SELECT loai_kham_sk, la_noi_tru, la_cap_cuu, nhom_noi_ngoai_tru
    FROM product.dim_loai_kham
),
expected AS (
    SELECT 'PatientPopulation.patientCount' AS member,
           COUNT(*) FILTER (WHERE bn_sk > 0)::NUMERIC AS expected_value
    FROM product.dim_benh_nhan

    UNION ALL
    SELECT 'PatientPopulation.deceasedPatientCount',
           COUNT(*) FILTER (WHERE bn_sk > 0 AND co_ghi_nhan_tu_vong)::NUMERIC
    FROM product.dim_benh_nhan

    UNION ALL
    SELECT 'PatientPopulation.deceasedRate',
           1.0 * COUNT(*) FILTER (WHERE bn_sk > 0 AND co_ghi_nhan_tu_vong)
           / NULLIF(COUNT(*) FILTER (WHERE bn_sk > 0), 0)
    FROM product.dim_benh_nhan

    UNION ALL
    SELECT 'EncounterAnalytics.encounterCount', SUM(so_luot_kham)::NUMERIC
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.uniqueEncounterPatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END)::NUMERIC
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.encountersPerPatient',
           SUM(so_luot_kham)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END), 0)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.newPatientCount',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 AND la_luot_dau THEN bn_sk END)::NUMERIC
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.returningPatientCount',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 AND NOT la_luot_dau THEN bn_sk END)::NUMERIC
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.inpatientEncounterCount',
           SUM(lk.so_luot_kham) FILTER (WHERE lt.la_noi_tru)::NUMERIC
    FROM product.fact_luot_kham lk
    JOIN encounter_types lt USING (loai_kham_sk)

    UNION ALL
    SELECT 'EncounterAnalytics.outpatientEncounterCount',
           SUM(lk.so_luot_kham) FILTER (WHERE lt.nhom_noi_ngoai_tru = 'ngoại trú')::NUMERIC
    FROM product.fact_luot_kham lk
    JOIN encounter_types lt USING (loai_kham_sk)

    UNION ALL
    SELECT 'EncounterAnalytics.emergencyEncounterCount',
           SUM(lk.so_luot_kham) FILTER (WHERE lt.la_cap_cuu)::NUMERIC
    FROM product.fact_luot_kham lk
    JOIN encounter_types lt USING (loai_kham_sk)

    UNION ALL
    SELECT 'EncounterAnalytics.averageEncounterDurationMinutes', AVG(thoi_gian_kham_phut)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterAnalytics.averageLengthOfStayDays', AVG(lk.so_ngay_nam_vien)
    FROM product.fact_luot_kham lk
    JOIN encounter_types lt USING (loai_kham_sk)
    WHERE lt.la_noi_tru

    UNION ALL
    SELECT 'EncounterCostAnalytics.totalEncounterBaseCost', SUM(chi_phi_co_ban)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.totalEncounterClaimCost', SUM(tong_chi_phi_claim)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.totalEncounterPayerCoverage', SUM(tien_bh_chi_tra)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.totalEncounterOutOfPocket', SUM(tien_tu_tra)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.averageEncounterClaimCost', AVG(tong_chi_phi_claim)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.encounterCoverageRate',
           1.0 * SUM(tien_bh_chi_tra) / NULLIF(SUM(tong_chi_phi_claim), 0)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'EncounterCostAnalytics.encounterClaimCostPerPatient',
           SUM(tong_chi_phi_claim)
           / NULLIF(COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END), 0)
    FROM product.fact_luot_kham

    UNION ALL
    SELECT 'DiseaseAnalytics.diagnosisEventCount', SUM(so_chan_doan)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.uniqueDiagnosedPatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.diseaseEventCount',
           SUM(so_chan_doan) FILTER (WHERE la_benh_thuc_su)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.uniqueDiseasePatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 AND la_benh_thuc_su THEN bn_sk END)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.activeDiseaseEventCount',
           SUM(so_chan_doan) FILTER (WHERE la_benh_thuc_su AND la_hoat_dong_tai_ngay_chot)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.chronicDiseaseEventCount',
           SUM(so_chan_doan) FILTER (WHERE la_benh_thuc_su AND la_man_tinh)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.uniqueChronicDiseasePatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 AND la_benh_thuc_su AND la_man_tinh THEN bn_sk END)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.distinctPatientDiseasePairs',
           COUNT(DISTINCT CASE
               WHEN bn_sk > 0 AND chan_doan_sk > 0 AND la_benh_thuc_su
               THEN CONCAT(bn_sk::TEXT, ':', chan_doan_sk::TEXT)
           END)::NUMERIC
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.averageDiseasesPerDiseasePatient',
           COUNT(DISTINCT CASE
               WHEN bn_sk > 0 AND chan_doan_sk > 0 AND la_benh_thuc_su
               THEN CONCAT(bn_sk::TEXT, ':', chan_doan_sk::TEXT)
           END)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN bn_sk > 0 AND la_benh_thuc_su THEN bn_sk END), 0)
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.diagnosesPerLinkedEncounter',
           SUM(so_chan_doan) FILTER (WHERE luot_kham_sk > 0)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN luot_kham_sk > 0 THEN luot_kham_sk END), 0)
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'DiseaseAnalytics.averageDiseaseDurationDays',
           AVG(thoi_gian_benh_ngay_tai_ngay_chot) FILTER (WHERE la_benh_thuc_su)
    FROM product.fact_chan_doan

    UNION ALL
    SELECT 'MedicationAnalytics.medicationEventCount', SUM(so_lan_ke)::NUMERIC
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.uniqueMedicationPatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END)::NUMERIC
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.medicationEventsPerPatient',
           SUM(so_lan_ke)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END), 0)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.totalDispenses', SUM(COALESCE(so_lan_cap, 0))::NUMERIC
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.averageMedicationDurationDays', AVG(so_ngay_su_dung)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.activeMedicationEventCount',
           SUM(so_lan_ke) FILTER (WHERE la_dang_su_dung_tai_ngay_chot)::NUMERIC
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.medicationEventsPerLinkedEncounter',
           SUM(so_lan_ke) FILTER (WHERE luot_kham_sk > 0)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN luot_kham_sk > 0 THEN luot_kham_sk END), 0)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.totalMedicationBaseCost', SUM(chi_phi_co_ban)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.totalMedicationCost', SUM(tong_chi_phi)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.averageMedicationCost', AVG(tong_chi_phi)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'MedicationAnalytics.totalMedicationPayerCoverage', SUM(tien_bh_chi_tra)
    FROM product.fact_ke_don_thuoc

    UNION ALL
    SELECT 'ObservationAnalytics.observationCount', SUM(so_quan_sat)::NUMERIC
    FROM product.fact_quan_sat

    UNION ALL
    SELECT 'ObservationAnalytics.laboratoryObservationCount',
           SUM(so_quan_sat) FILTER (WHERE ma_nhom_quan_sat = 'laboratory')::NUMERIC
    FROM product.fact_quan_sat

    UNION ALL
    SELECT 'ObservationAnalytics.uniqueObservedPatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END)::NUMERIC
    FROM product.fact_quan_sat

    UNION ALL
    SELECT 'ObservationAnalytics.observationsPerLinkedEncounter',
           SUM(so_quan_sat) FILTER (WHERE luot_kham_sk > 0)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN luot_kham_sk > 0 THEN luot_kham_sk END), 0)
    FROM product.fact_quan_sat

    UNION ALL
    SELECT 'ObservationAnalytics.labsPerLinkedEncounter',
           SUM(so_quan_sat) FILTER (
               WHERE luot_kham_sk > 0 AND ma_nhom_quan_sat = 'laboratory'
           )::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE
               WHEN luot_kham_sk > 0 AND ma_nhom_quan_sat = 'laboratory' THEN luot_kham_sk
           END), 0)
    FROM product.fact_quan_sat

    UNION ALL
    SELECT 'ProcedureAnalytics.procedureEventCount', SUM(so_thu_thuat)::NUMERIC
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.uniqueProcedurePatients',
           COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END)::NUMERIC
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.proceduresPerPatient',
           SUM(so_thu_thuat)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN bn_sk > 0 THEN bn_sk END), 0)
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.proceduresPerLinkedEncounter',
           SUM(so_thu_thuat) FILTER (WHERE luot_kham_sk > 0)::NUMERIC
           / NULLIF(COUNT(DISTINCT CASE WHEN luot_kham_sk > 0 THEN luot_kham_sk END), 0)
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.averageProcedureDurationMinutes', AVG(thoi_gian_thuc_hien_phut)
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.totalProcedureCost', SUM(chi_phi_co_ban)
    FROM product.fact_thu_thuat

    UNION ALL
    SELECT 'ProcedureAnalytics.averageProcedureCost', AVG(chi_phi_co_ban)
    FROM product.fact_thu_thuat
)
SELECT member, expected_value
FROM expected
ORDER BY member;
