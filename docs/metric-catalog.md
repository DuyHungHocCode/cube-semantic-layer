# Metric Catalog - Phase 1

Catalog máy đọc đầy đủ 57 public metrics nằm tại `metadata/metric_catalog.yml`. Mọi metric có owner, source grain, aggregation, additivity, time semantics và warning. Mọi rate trả ratio `0..1`; Cube format ratio bằng `percent_2`.

## Population

| Metric | Ý nghĩa |
|---|---|
| `PatientPopulation.patientCount` | Tổng population, loại technical members |
| `PatientPopulation.deceasedPatientCount` | Bệnh nhân có ghi nhận tử vong |
| `PatientPopulation.deceasedRate` | Recorded-death patients / population, ratio `0..1` |

## Encounter

| Metric | Ý nghĩa |
|---|---|
| `EncounterAnalytics.encounterCount` | Tổng lượt khám |
| `EncounterAnalytics.uniqueEncounterPatients` | Distinct bệnh nhân được khám |
| `EncounterAnalytics.encountersPerPatient` | Lượt khám / bệnh nhân được khám |
| `EncounterAnalytics.newPatientCount` | First-ever-in-loaded-history patients trong kỳ |
| `EncounterAnalytics.returningPatientCount` | Patients có non-first encounter trong kỳ |
| `EncounterAnalytics.inpatientEncounterCount` | Lượt nội trú |
| `EncounterAnalytics.outpatientEncounterCount` | Lượt ngoại trú |
| `EncounterAnalytics.emergencyEncounterCount` | Lượt cấp cứu |
| `EncounterAnalytics.averageEncounterDurationMinutes` | Duration encounter trung bình |
| `EncounterAnalytics.averageLengthOfStayDays` | LOS trung bình của inpatient |

## Encounter Cost

| Metric | Ý nghĩa |
|---|---|
| `EncounterCostAnalytics.totalEncounterBaseCost` | Tổng base cost ở encounter fact |
| `EncounterCostAnalytics.totalEncounterClaimCost` | Tổng claim cost ở encounter fact |
| `EncounterCostAnalytics.totalEncounterPayerCoverage` | Tổng payer coverage |
| `EncounterCostAnalytics.totalEncounterOutOfPocket` | Tổng claim cost trừ coverage |
| `EncounterCostAnalytics.averageEncounterClaimCost` | Claim cost trung bình mỗi encounter |
| `EncounterCostAnalytics.encounterCoverageRate` | Sum coverage / sum claim cost, ratio `0..1` |
| `EncounterCostAnalytics.encounterClaimCostPerPatient` | Claim cost / distinct encounter patients |

## Disease

| Metric | Ý nghĩa |
|---|---|
| `DiseaseAnalytics.diagnosisEventCount` | Tất cả condition events |
| `DiseaseAnalytics.uniqueDiagnosedPatients` | Distinct bệnh nhân có bất kỳ condition event |
| `DiseaseAnalytics.diseaseEventCount` | Condition events có disease flag |
| `DiseaseAnalytics.uniqueDiseasePatients` | Distinct bệnh nhân có disease event |
| `DiseaseAnalytics.activeDiseaseEventCount` | Disease events active tại data cutoff |
| `DiseaseAnalytics.chronicDiseaseEventCount` | Disease events được đánh dấu chronic |
| `DiseaseAnalytics.uniqueChronicDiseasePatients` | Distinct bệnh nhân có chronic disease event |
| `DiseaseAnalytics.distinctPatientDiseasePairs` | Distinct cặp patient-disease |
| `DiseaseAnalytics.averageDiseasesPerDiseasePatient` | Patient-disease pairs / disease patients |
| `DiseaseAnalytics.diagnosesPerLinkedEncounter` | Linked condition events / linked encounters |
| `DiseaseAnalytics.averageDiseaseDurationDays` | Duration trung bình của disease events tại cutoff |

## Medication

| Metric | Ý nghĩa |
|---|---|
| `MedicationAnalytics.medicationEventCount` | Dòng thuốc được kê; không phải prescription headers |
| `MedicationAnalytics.uniqueMedicationPatients` | Distinct bệnh nhân có medication event |
| `MedicationAnalytics.medicationEventsPerPatient` | Medication rows / distinct medication patients |
| `MedicationAnalytics.totalDispenses` | Tổng số lần cấp |
| `MedicationAnalytics.averageMedicationDurationDays` | Duration trung bình |
| `MedicationAnalytics.activeMedicationEventCount` | Medication rows active tại data cutoff |
| `MedicationAnalytics.medicationEventsPerLinkedEncounter` | Linked medication rows / linked encounters |
| `MedicationAnalytics.totalMedicationBaseCost` | Tổng base cost ở medication fact |
| `MedicationAnalytics.totalMedicationCost` | Tổng medication cost trong fact |
| `MedicationAnalytics.averageMedicationCost` | Medication cost trung bình mỗi medication row |
| `MedicationAnalytics.totalMedicationPayerCoverage` | Tổng payer coverage ở medication fact |

## Observation

| Metric | Ý nghĩa |
|---|---|
| `ObservationAnalytics.observationCount` | Mọi observation category |
| `ObservationAnalytics.laboratoryObservationCount` | Laboratory observation events |
| `ObservationAnalytics.uniqueObservedPatients` | Distinct bệnh nhân có observation |
| `ObservationAnalytics.observationsPerLinkedEncounter` | Linked observations / linked encounters |
| `ObservationAnalytics.labsPerLinkedEncounter` | Linked laboratory observations / encounters có laboratory observation |
| `ObservationAnalytics.averageNumericValue` | Average numeric trong cùng code/unit/type |
| `ObservationAnalytics.minimumNumericValue` | Minimum numeric trong cùng code/unit/type |
| `ObservationAnalytics.maximumNumericValue` | Maximum numeric trong cùng code/unit/type |

## Procedure

| Metric | Ý nghĩa |
|---|---|
| `ProcedureAnalytics.procedureEventCount` | Tổng procedure events |
| `ProcedureAnalytics.uniqueProcedurePatients` | Distinct bệnh nhân có procedure |
| `ProcedureAnalytics.proceduresPerPatient` | Procedure events / distinct procedure patients |
| `ProcedureAnalytics.proceduresPerLinkedEncounter` | Linked procedures / linked encounters |
| `ProcedureAnalytics.averageProcedureDurationMinutes` | Duration procedure trung bình |
| `ProcedureAnalytics.totalProcedureCost` | Tổng procedure base cost |
| `ProcedureAnalytics.averageProcedureCost` | Procedure base cost trung bình mỗi event |

## Non-additive Rules

- Không cộng distinct counts giữa các tháng để tạo distinct count nhiều tháng.
- Không cộng average hoặc ratio giữa các nhóm.
- Coverage rate luôn tính từ tổng numerator và denominator.
- Denominator bằng 0 trả `NULL`; không thay bằng 0%.
- Disease/chronic metrics phụ thuộc upstream classification và cutoff.
- Không cộng costs từ encounter, medication và procedure.
