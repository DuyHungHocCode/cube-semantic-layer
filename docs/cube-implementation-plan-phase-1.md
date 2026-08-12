# Cube Implementation Plan - Giai đoạn 1

> Kế hoạch lịch sử đã được thay thế bởi `cube-implementation-plan-phase-1-v2.md`.

## 1. Scope

Triển khai Cube Core semantic layer cho product phase 1 theo `semantic-layer-design-phase-1.md`:

- 18 internal base cubes.
- 8 curated public views.
- Metric, dimension, segment và AI metadata cho patient, encounter, disease, medication, observation, procedure, encounter cost và hospital performance.
- Source reconciliation, grain, join, fan-out, ratio, time và view tests.
- Không triển khai readmission, patient journey, co-morbidity, co-prescription, abnormal rate, department/bed analytics hoặc predictive models.

## 2. Source Assumptions

1. Schema vật lý authoritative là `product`, không phải `mart_healthcare`.
2. Tên table authoritative là tên trong `db/product/04_create_dim_tables.sql` và `05_create_fact_tables.sql`.
3. Product build và `db/product/06_quality_checks.sql` phải pass trước semantic reconciliation.
4. Technical keys `0/-1` không được tính như business entity.
5. `la_luot_dau` là lượt đầu trong toàn bộ lịch sử đã nạp.
6. Disease metrics tin cậy `la_benh_thuc_su`; chronic metrics dùng logic đã materialize trong fact.
7. Coverage bằng 0 là giá trị nguồn, không tự đổi thành NULL.
8. Clinical event có `luot_kham_sk = 0` được giữ trong tổng event nhưng loại khỏi linked-encounter metrics.
9. Encounter organization là đường chính cho hospital analytics; provider specialty không được đổi tên thành khoa.
10. Không cộng measures từ hai fact khác grain trong cùng query/view.

## 3. Modeling Syntax Decision

### Đề xuất

Sử dụng YAML vì project chưa có model hiện hữu, skill quy định YAML là mặc định, và YAML dễ review semantic contract. Giữ convention dự án:

- Cube/View names: PascalCase.
- Members: camelCase.
- Physical SQL names: tiếng Việt `snake_case` đúng DDL.
- Description, title, AI context: tiếng Việt.
- Một cube/view mỗi file.

### Điều kiện trước code generation

Pin phiên bản Docker Cube thay cho `cubejs/cube:latest`, sau đó xác nhận cú pháp hiện hành cho:

- YAML views và `join_path`.
- Filtered/calculated measures.
- `public: false`.
- Member-level `meta.ai_context`.
- Segments và custom SQL dimensions.

Nếu team quyết định giữ JavaScript theo skeleton cũ trong `AGENTS.md`, semantic design không đổi; chỉ đổi serialization và file extension. Quyết định này phải được chốt tại review gate.

## 4. Target Project Structure

```text
cube/
├── cube.js
└── model/
    ├── cubes/
    │   ├── reference/
    │   ├── patient/
    │   ├── organization/
    │   ├── insurance/
    │   ├── encounter/
    │   ├── clinical/
    │   └── medication/
    └── views/
        ├── patient/
        ├── encounter/
        ├── clinical/
        ├── medication/
        └── organization/

metadata/
├── metric_catalog.yml
├── dimension_catalog.yml
└── question_examples.yml

tests/
├── semantic/
│   ├── phase1_reconciliation.sql
│   └── expected_members.yml
└── test_cube_queries.py

docs/
├── semantic-layer.md
├── metric-catalog.md
└── cube-setup.md
```

## 5. Cube Implementation Order

1. Pin Cube version and verify YAML syntax against official documentation for that version.
2. Implement reference/entity dimensions without measures.
3. Implement `BasePatients` and population measures.
4. Implement `BaseEncounterTypes`, `BaseEncounters` and encounter measures.
5. Implement `BaseEncounterContexts` without measures.
6. Implement four clinical event cubes independently.
7. Add joins and validate cardinality before adding derived measures.
8. Add ratios, filtered measures and segments.
9. Implement public views one domain at a time.
10. Add AI metadata and hidden member rules.
11. Add reconciliation and semantic API tests.
12. Evaluate pre-aggregations only after query workload is observed.

## 6. File-by-file Cube Plan

### Reference và entity cubes

| File | Cube/source | Members chính | Joins | Validation |
|---|---|---|---|---|
| `cube/model/cubes/reference/base_dates.yml` | BaseDates / `product.dim_ngay` | dateKey hidden PK, fullDate, year, quarter, month, ISO week, season, weekend | None | PK unique; exclude technical dates from public paths |
| `cube/model/cubes/reference/base_patient_geographies.yml` | BasePatientGeographies / `product.dim_dia_ly` | geographyKey hidden PK, state, county, city, postalCode, completeness | None | Role riêng cho nơi cư trú; PK unique |
| `cube/model/cubes/reference/base_organization_geographies.yml` | BaseOrganizationGeographies / `product.dim_dia_ly` | geographyKey hidden PK, state, county, city, postalCode, completeness | None | Role riêng cho cơ sở; PK unique |
| `cube/model/cubes/organization/base_organizations.yml` | BaseOrganizations / `product.dim_to_chuc` | organizationKey hidden PK, organizationName, facilityType, state/city via organization geography | OrganizationGeography many-to-one | Joining geography does not change organization count |
| `cube/model/cubes/organization/base_providers.yml` | BaseProviders / `product.dim_nhan_vien` | providerKey hidden PK, providerGender, sourceSpecialty; name internal | None ở phase 1 | Specialty remains provider specialty, not department; không tạo path organization thứ hai |
| `cube/model/cubes/insurance/base_payers.yml` | BasePayers / `product.dim_bao_hiem` | payerKey hidden PK, payerName, payerType, headquartersState | None | Snapshot fields remain internal |
| `cube/model/cubes/encounter/base_encounter_types.yml` | BaseEncounterTypes / `product.dim_loai_kham` | classCode, className, inpatientOutpatientGroup, isInpatient, isEmergency | None | Seed values reconcile; unknown class visible as unclassified |
| `cube/model/cubes/clinical/base_diagnosis_concepts.yml` | BaseDiagnosisConcepts / `product.dim_chan_doan` | code, name, system, domain, semanticClass, normalizedGroup, disease/chronic catalog flags | None | PK is `chan_doan_sk`; never use `kn_id` as semantic PK |
| `cube/model/cubes/medication/base_medications.yml` | BaseMedications / `product.dim_thuoc` | code, name, system, ingredient, strength, form, drugGroup, genericBrand | None | Empty enrichment remains NULL, not guessed from text |
| `cube/model/cubes/clinical/base_observation_types.yml` | BaseObservationTypes / `product.dim_quan_sat` | code, name, system, normalizedGroup | None | No measure on type dimension |
| `cube/model/cubes/clinical/base_procedure_types.yml` | BaseProcedureTypes / `product.dim_thu_thuat` | code, name, system, group, class | None | Description states procedure is not necessarily surgery |

### Patient cube

#### `cube/model/cubes/patient/base_patients.yml`

Purpose: model one patient row and own population-level metrics.

Create:

- Hidden primary key: `patientKey` from `bn_sk`.
- Hidden identifiers: `patientId` and all technical date/geography keys.
- Public dimensions: gender, raceSource, ethnicity, maritalStatus, hasRecordedDeath.
- Public dimensions through joins: residentialState, residentialCounty, residentialCity, birthDate.
- Internal fields: firstName, lastName, address, reported expense/coverage snapshots.
- Measures: patientCount, deceasedPatientCount, deceasedRate.
- Joins: BasePatientGeographies on residential geography; BaseDates on birth date.

Special rules:

- Filter patient measures to `bn_sk > 0`.
- Do not implement currentAge/ageGroup until a stable reference date is materialized.
- Do not expose patient snapshot cost measures.

Validation:

- `patientCount = COUNT(*) WHERE bn_sk > 0`.
- Technical members do not appear in public results.
- Joining residential geography does not alter patientCount.

### Encounter cubes

#### `cube/model/cubes/encounter/base_encounters.yml`

Purpose: own encounter volume, patient reach, duration and encounter-cost metrics at one-row-per-encounter grain.

Create:

- Hidden primary key `encounterKey`; hidden `encounterId` and foreign keys.
- Time dimensions `encounterStartAt`, `encounterEndAt`.
- Dimensions `ageAtEncounter`, `ageGroupAtEncounter`, `encounterSequence`, `isFirstEncounter`.
- Base measures: encounterCount, uniqueEncounterPatients, newPatientCount, returningPatientCount.
- Duration measures: averageEncounterDurationMinutes, averageLengthOfStayDays.
- Cost measures: totals, averages, coverage rate and claim cost per encounter patient.
- Filtered measures: inpatientEncounterCount, outpatientEncounterCount, emergencyEncounterCount.
- Segments: inpatientEncounters, outpatientEncounters, emergencyEncounters, firstEncounters, returningEncounters.
- Joins: Patients, Organizations, Providers, Payers, EncounterTypes; all many-to-one.

Special rules:

- Hospital path uses direct `to_chuc_sk`.
- Do not expose organization through provider in encounter views.
- Ratios use reusable sum/count measures and return NULL for zero denominator.
- `newPatientCount` means first encounter in loaded history.

Validation:

- Encounter count equals source row count.
- Distinct patient count matches source SQL across day/month/year.
- Organization/provider/type joins do not change global encounter count.
- Coverage numerator and denominator reconcile independently.
- Inpatient LOS only includes inpatient rows with non-null duration.

#### `cube/model/cubes/encounter/base_encounter_contexts.yml`

Purpose: provide encounter dimensions to clinical event views without exposing encounter measures or a second patient path.

Create:

- Hidden primary key `encounterContextKey` from `luot_kham_sk`.
- Dimensions: encounterId hidden, class/type through join, start/end time, organization, provider specialty and payer through joins.
- No measures.
- No join to BasePatients.
- Joins: Organizations, Providers, EncounterTypes. Không join Patients hoặc Payers.

Validation:

- Model contains no measure.
- Clinical event totals do not change after adding encounter type or organization dimensions.
- Events with `luot_kham_sk = 0` remain in totals when encounter dimensions are not selected.

### Clinical fact cubes

#### `cube/model/cubes/clinical/base_condition_events.yml`

Purpose: model condition events and own diagnosis/disease/chronic metrics.

Create:

- Hidden primary key `conditionEventKey`; hidden source hash/audit ID.
- Dimensions: conditionStartDate, conditionEndDate, dataCutoffDate, ageAtDiagnosis, ageGroupAtDiagnosis, isActiveAtCutoff, isDisease, isChronic, chronicDeterminationSource.
- Measures listed in the condition metric catalog.
- Segments: diseases, activeDiseases, chronicDiseases, linkedEncounterConditions.
- Joins: Patients, DiagnosisConcepts, EncounterContexts.

Special rules:

- Disease measures always filter `la_benh_thuc_su`.
- Ba date dimensions dùng `CASE WHEN *_sk > 0 THEN TO_DATE(*_sk::text, 'YYYYMMDD') END` để không cần ba join alias tới `dim_ngay`.
- Linked-encounter ratios filter `luot_kham_sk > 0` in numerator and denominator.
- Patient-disease pair identity is deterministic composite `bn_sk + chan_doan_sk`.
- Encounter-owned measures are never included.

Validation:

- Diagnosis event count equals source rows.
- Disease event count reconciles to flag filter.
- Distinct patient-disease pairs reconcile at total and diagnosis breakdown.
- Adding patient demographics or diagnosis dimensions does not alter totals.

#### `cube/model/cubes/medication/base_medication_events.yml`

Purpose: model one prescribed medication line and own medication utilization/cost metrics.

Create:

- Hidden primary key and audit/hash dimensions.
- Dimensions: start/end/cutoff time, age/group at prescription, active-at-cutoff.
- Measures listed in medication metric catalog.
- Segments: activeMedications, linkedEncounterMedications.
- Joins: Patients, Medications, Payers, DiagnosisConcepts as reason role, EncounterContexts.

Special rules:

- Public naming uses “lần kê thuốc” or “dòng thuốc được kê”, never “đơn thuốc”.
- Reason concept is not generalized to all diseases of the patient.
- Medication costs remain separate from encounter/procedure costs.

Validation:

- Event count, dispenses and costs reconcile independently.
- Adding medication, reason, patient or encounter dimensions does not multiply totals.
- Active count reconciles at cutoff.

#### `cube/model/cubes/clinical/base_observation_events.yml`

Purpose: model observation events while separating laboratory from other categories.

Create:

- Hidden primary key and audit/hash dimensions.
- Dimensions: measuredAt, category, valueType, unit, numericValue as measure input, textValue, rawValue, age/group at measurement, abnormal flag internal/nullable.
- Measures listed in observation metric catalog.
- Segments: laboratoryObservations, vitalSignObservations, surveyObservations, linkedEncounterObservations, numericObservations.
- Joins: Patients, ObservationTypes, EncounterContexts.

Special rules:

- No abnormal-rate measure.
- Numeric aggregate descriptions require same observation code, unit and compatible value type.
- Observation totals include rows without encounter; linked ratios do not.

Validation:

- Observation count and laboratory count reconcile.
- Numeric avg/min/max match source SQL for at least three LOINC + unit combinations.
- Selecting encounter dimensions does not change totals for linked rows.
- Query documentation demonstrates that mixing units is invalid.

#### `cube/model/cubes/clinical/base_procedure_events.yml`

Purpose: model procedure event volume, duration and cost.

Create:

- Hidden primary key and audit/hash dimensions.
- Dimensions: procedureStartAt, procedureEndAt, age/group at event.
- Measures listed in procedure metric catalog.
- Segments: linkedEncounterProcedures, inpatientProcedures, outpatientProcedures.
- Joins: Patients, ProcedureTypes, DiagnosisConcepts as reason role, EncounterContexts.

Special rules:

- Public labels use “thủ thuật/procedure”, not “phẫu thuật” or “điều trị” by default.
- Reason concept is the recorded procedure reason only.
- Procedure cost remains separate from encounter claim cost.

Validation:

- Event count, duration and cost reconcile.
- Inpatient/outpatient breakdown uses encounter context and preserves linked totals.
- Adding reason/patient dimensions does not multiply measures.

## 7. Join Implementation Order

1. Dimension-only joins: patient-geography, organization-geography, provider-organization.
2. Encounter direct many-to-one joins.
3. Validate no count changes for every encounter dimension.
4. Clinical event direct patient and concept joins.
5. Clinical event -> encounter context joins.
6. Validate unknown encounter behavior and linked-only measures.
7. Do not add any fact-to-fact join.

## 8. Measure Implementation Order

1. Row counts and count distinct business entities.
2. Filtered counts using materialized flags.
3. Additive sums within one fact.
4. Averages with documented denominator/null behavior.
5. Ratios from reusable numerator and denominator measures.
6. Composite distinct patient-disease pairs.
7. Segments after equivalent raw filters pass reconciliation.

## 9. View Implementation Plan

| File | Base cube | Includes | Excludes | Validation |
|---|---|---|---|---|
| `cube/model/views/patient/patient_population.yml` | BasePatients | Population metrics, demographics, residential geography, birth date | Names, IDs, addresses, current age until cutoff model exists | Count by gender/location reconciles |
| `cube/model/views/encounter/encounter_analytics.yml` | BaseEncounters | Volume, unique patients, first/return, time, type, demographics, organization/provider specialty/payer | Patient-owned measures, clinical fact measures | Monthly/type/org totals preserve grand total |
| `cube/model/views/clinical/disease_analytics.yml` | BaseConditionEvents | Diagnosis/disease/chronic metrics, diagnosis concept, event age, patient demographics/location, encounter context | Encounter measures, medication/observation/procedure measures | Disease vs diagnosis semantics tested |
| `cube/model/views/medication/medication_analytics.yml` | BaseMedicationEvents | Medication utilization, duration, cost, drug, reason, age, patient and encounter context | Encounter/procedure costs | Top drugs and reason breakdown reconcile |
| `cube/model/views/clinical/observation_analytics.yml` | BaseObservationEvents | Observation/lab counts, numeric stats, code/category/unit/type, patient and encounter context | Abnormal rate, lab cost | Code+unit numeric tests pass |
| `cube/model/views/clinical/procedure_analytics.yml` | BaseProcedureEvents | Procedure volume, duration, cost, type/reason, patient and encounter context | Treatment outcome semantics | Type/org/inpatient breakdown reconciles |
| `cube/model/views/organization/hospital_performance.yml` | BaseEncounters | Encounter count, unique patients, LOS, encounter cost by organization/type/time | Bed occupancy, readmission, transfer, mortality | Organization totals equal encounter view |
| `cube/model/views/encounter/encounter_cost_analytics.yml` | BaseEncounters | Encounter base/claim/coverage/out-of-pocket metrics by time/org/payer/type/demographics | Medication/procedure/lab costs | Cost reconciliation and ratio tests |

## 10. AI Metadata

Every public measure/dimension must have Vietnamese description. Add `meta.ai_context` only where it prevents wrong member selection.

Required mappings:

| User phrase | Preferred member | Avoid |
|---|---|---|
| tổng số bệnh nhân | PatientPopulation.patientCount | Encounter unique patients |
| bệnh nhân được khám | EncounterAnalytics.uniqueEncounterPatients | Population count |
| số lượt khám | EncounterAnalytics.encounterCount | Patient count |
| bệnh | DiseaseAnalytics disease-filtered measures | All diagnosis events |
| chẩn đoán | DiseaseAnalytics.diagnosisEventCount | Disease-only count |
| xét nghiệm | ObservationAnalytics laboratory measures | Observation count |
| đơn thuốc | Không map trực tiếp; giải thích source chỉ có medication event | medicationEventCount gọi sai tên |
| khoa | Không map sang specialty | Provider specialty |
| tổng chi phí y tế | Không có metric phase 1 | Cộng chi phí nhiều facts |

## 11. Access Policies

Phase 1 không thêm row-level access policy vì chưa có security context/tenant rule.

Member visibility:

- Hide all surrogate keys, UUIDs, hashes và audit IDs.
- Hide patient names/address and exact coordinates from public views.
- Hide provider name by default.
- Keep organization name, clinical codes/descriptions and aggregate cost measures public.
- Document synthetic-data status; synthetic không có nghĩa mọi identifier nên public.

Nếu sau này có organization-scoped access, thiết kế policy riêng sau khi xác định security context contract. Không suy diễn policy từ `to_chuc_sk` ở lượt này.

## 12. Pre-aggregations

Không triển khai trong code generation đầu tiên.

Sau khi semantic tests pass và có workload evidence, đánh giá lần lượt:

1. EncounterMonthly.
2. DiseaseMonthly.
3. MedicationMonthly.
4. ObservationDaily.

Mỗi candidate chỉ được thêm khi có query target, freshness SLA, partition strategy và test equality với non-pre-aggregated query.

## 13. Tests

### `tests/semantic/phase1_reconciliation.sql`

Purpose: independent source SQL expected results.

Create assertions for:

- Row counts và non-null/unique PK của 5 facts.
- Population count loại technical rows.
- Encounter count/distinct patients by total, month, type, organization.
- First/return patient counts.
- Inpatient count và average LOS.
- Encounter cost numerator/denominator/coverage rate.
- Diagnosis vs disease counts và patient-disease pairs.
- Medication events, dispenses và costs.
- Observation/laboratory counts và numeric stats theo code+unit.
- Procedure events, duration và cost.
- Linked encounter counts loại key `0`.

### `tests/semantic/expected_members.yml`

Purpose: contract cho public view/member visibility.

Record:

- Required views.
- Required measures/dimensions.
- Hidden technical/PII-like members.
- AI context phrases cần có.

### `tests/test_cube_queries.py`

Purpose: query Cube API và so sánh với expected SQL.

Test groups:

1. Model/view metadata compiles and exposes only intended members.
2. Source reconciliation at total and dimension breakdowns.
3. Many-to-one join invariance.
4. Clinical event totals with and without encounter context.
5. Distinct counts over one and multiple months.
6. Ratio zero-denominator behavior.
7. Time grouping day/month/year and null end dates.
8. Observation code+unit numeric examples.
9. No public universal multi-fact view exists.
10. Unsupported members such as abnormalRate/readmissionRate are absent.

Use Python standard library HTTP client hoặc dependency đã được team chấp thuận; không cần thêm framework ngoài `pytest` hiện có.

## 14. Example Semantic Queries

Mỗi query sẽ có source SQL và Cube payload tương ứng:

1. Tổng số bệnh nhân theo giới tính.
2. Số lượt khám và bệnh nhân được khám theo tháng.
3. Bệnh nhân mới/tái khám theo năm.
4. Lượt khám nội trú/ngoại trú theo bệnh viện.
5. Average LOS theo bệnh viện.
6. Top disease theo distinct patients, không dùng all-diagnosis count.
7. Chronic disease patients theo age group tại diagnosis.
8. Top medication events và total medication cost.
9. Laboratory observation count theo LOINC.
10. Average numeric observation theo LOINC + unit.
11. Top procedures và procedure cost.
12. Encounter coverage rate theo payer và encounter type.

## 15. Metadata Files

### `metadata/metric_catalog.yml`

Create one contract per public measure:

- name, display_name, definition.
- cube/view member.
- owner entity and source grain.
- aggregation and additivity.
- numerator/denominator for ratios.
- default time dimension.
- valid/invalid dimensions.
- aliases, business warnings and evidence state.

### `metadata/dimension_catalog.yml`

Create one contract per public dimension:

- name, display_name, source entity/field.
- type and business definition.
- aliases/known values.
- hierarchy if stable.
- sensitivity and evidence.

### `metadata/question_examples.yml`

Add at least the 12 supported examples above and explicit negative guidance for unsupported questions. Each example maps to one public view and avoids joining multiple facts.

## 16. Documentation Files

### `docs/semantic-layer.md`

Document architecture, internal cube/public view pattern, graph, grain, join rules, fan-out restrictions, time semantics and unsupported capabilities.

### `docs/metric-catalog.md`

Human-readable render of public metric contracts, including additivity and denominator warnings.

### `docs/cube-setup.md`

Document pinned Cube image, environment variables, model mount, startup/healthcheck commands for the user to run, metadata endpoint and test commands. Important commands must be explained and left for the user to execute according to project rules.

### `README.md`

Create a concise project entry point linking database design, Cube setup, semantic model, metric catalog and supported phase-1 questions.

## 17. Existing Files to Update

| File | Change | Reason |
|---|---|---|
| `docker-compose.yml` | Pin approved Cube image version | Reproducible syntax/runtime |
| `.env.example` | Keep only documented Cube variables; verify no unsupported settings | Reproducible local setup |
| `cube/cube.js` | Keep minimal unless version requires config; do not add speculative security | Avoid unused logic |
| `Makefile` | Add safe model/test target descriptions after implementation | Existing `cube-test` only checks readiness |
| `.gitignore` | Ensure `.cubestore/`, `.env`, node modules and generated state are ignored | Prevent runtime artifacts/secrets |

## 18. Risks and Assumptions

| Risk | Implementation response |
|---|---|
| Runtime quality unknown | Do not claim release-ready until SQL quality/reconciliation passes |
| YAML syntax version-sensitive | Pin version and verify official docs before model code |
| Disease/chronic classification incomplete | Include provenance warnings and reconciliation tests |
| Current population age unavailable | Exclude age distribution from PatientPopulation phase 1 |
| Clinical event encounter link optional | Separate total-event and linked-encounter measures |
| Numeric observations can mix units | AI context, examples and unit-specific tests |
| Cost overlap across facts | No combined healthcare total and no multi-fact cost view |
| Department semantics absent | Do not alias provider specialty as department |
| No authorization contract | Hide sensitive members but defer row access policy |

## 19. Definition of Done

- Pinned Cube version is documented.
- Product quality checks pass when run by the user/team.
- All planned internal cubes compile.
- All 8 public views compile and expose only planned members.
- Every measure has Vietnamese description, owner, grain and additivity contract.
- Every ratio handles zero denominator and reconciles numerator/denominator.
- Every join has explicit cardinality and passes invariance tests.
- No public view joins multiple metric-bearing facts.
- Technical/PII-like members are hidden.
- Source SQL and Cube results reconcile for representative total/time/dimension filters.
- Unsupported KPIs are absent rather than approximated silently.
- Setup, semantic model, metric catalog and query examples are documented.
- Pre-aggregations remain deferred until workload evidence exists.

## 20. Review Gate

Code generation chỉ bắt đầu sau khi duyệt các quyết định sau:

1. Dùng YAML model thay cho JavaScript skeleton cũ.
2. Chỉ triển khai nhóm `P1` và `P1_LIMITED` trong semantic design.
3. Chấp nhận định nghĩa “bệnh nhân mới” là first encounter trong lịch sử đã nạp.
4. Chấp nhận không công bố population age group cho đến khi có cutoff-age upstream.
5. Chấp nhận tách hoàn toàn chi phí encounter, medication và procedure.
6. Chấp nhận không gọi procedure là treatment/phẫu thuật nếu chưa có classification.
7. Chấp nhận không map provider specialty thành khoa.

Trạng thái kế hoạch: `IMPLEMENTED_PENDING_RUNTIME_VALIDATION`.
