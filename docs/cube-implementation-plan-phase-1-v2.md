# Kế Hoạch Triển Khai Lại Cube Phase 1 - V2

> Trạng thái: đã được phê duyệt; static validation và 32 runtime integration tests đã pass. Product quality gate chưa được chạy lại trong lượt xác minh này.

## 1. Scope

Kế hoạch này triển khai lại semantic contract hiện có, không thay đổi star schema `product` và không mở rộng sang Phase 2.

Trong phạm vi:

- 18 internal base cubes và 8 curated public views.
- 57 measures hiện có, được chuẩn hóa về native aggregate/calculated measure.
- Public titles, descriptions, formats, units và AI metadata.
- Provider name cho các use case encounter/hospital/clinical context.
- Metric, dimension và question catalogs đầy đủ.
- Static, compile, source reconciliation, join, fan-out, ratio, time và public contract tests.
- REST query examples và tài liệu demo.

Ngoài phạm vi:

- Permission, access policy, security context, masking và tenant isolation.
- Readmission, patient journey, co-morbidity, co-prescription, abnormal rate, department, bed capacity và treatment outcomes.
- Pre-aggregations, Cube Store tuning và production hardening.
- Thay đổi source/staging/product DDL trừ khi runtime validation phát hiện defect upstream chặn semantic correctness.

## 2. Source Assumptions Và Decisions

1. DDL trong `db/product/` là authoritative.
2. Technical members có surrogate key `0/-1` không phải business entity.
3. Clinical event có `luot_kham_sk = 0` vẫn thuộc total event nhưng không thuộc linked-encounter denominator.
4. `la_luot_dau` nghĩa là encounter đầu trong lịch sử đã nạp, không phải ngày đăng ký.
5. Disease metrics tin cậy `la_benh_thuc_su`; chronic/active dùng cutoff đã materialize.
6. Encounter, medication và procedure costs là ba metric families độc lập.
7. Rate v2 trả ratio `0..1` và format `percent_2`; decision này đã được phê duyệt.
8. Base cubes tiếp tục `public: false` để curate interface, không để thực thi permission.
9. `cube.js` không chứa access/query blocking logic trong demo.
10. YAML syntax phải compile trên image pin `cubejs/cube:v1.7.18`; docs online chỉ là reference, runtime pin là arbiter cuối.

## 3. Target Project Structure

```text
cube/
├── cube.js
└── model/
    ├── cubes/
    │   ├── clinical/
    │   ├── encounter/
    │   ├── insurance/
    │   ├── medication/
    │   ├── organization/
    │   ├── patient/
    │   └── reference/
    └── views/
        ├── clinical/
        ├── encounter/
        ├── medication/
        ├── organization/
        └── patient/
metadata/
├── dimension_catalog.yml
├── metric_catalog.yml
└── question_examples.yml
tests/
├── semantic/
│   ├── expected_members.yml
│   └── phase1_reconciliation.sql
├── test_cube_queries.py
└── test_semantic_contracts.py
examples/
└── rest/
    └── phase1_queries.json
scripts/
└── validate_semantic_models.py
docs/
├── semantic-layer-reimplementation-phase-1.md
├── cube-implementation-plan-phase-1-v2.md
├── semantic-layer.md
├── metric-catalog.md
├── cube-setup.md
└── cube-core-user-guide.md
```

## 4. Implementation Order

1. Chốt rate contract `0..1` và phê duyệt kế hoạch v2.
2. Nâng static validator để khóa contract trước khi sửa YAML.
3. Chuẩn hóa 12 dimension/reference/entity cubes không sở hữu metric.
4. Chuẩn hóa `BasePatients` và ba population measures.
5. Chuẩn hóa `BaseEncounters`, `BaseEncounterContexts` và encounter metric family.
6. Chuẩn hóa bốn clinical event cubes theo cùng aggregate pattern.
7. Cập nhật 8 views và exact public-member allowlist.
8. Đồng bộ ba metadata catalogs.
9. Mở rộng source reconciliation và API integration tests.
10. Thêm REST examples và cập nhật docs.
11. Chạy static checks.
12. Chỉ khi user cho phép: chạy product quality, Cube compile/API và integration reconciliation.

## 5. Cube File Plan

### Reference Và Entity Cubes

| File | Purpose/source | Thay đổi | Joins/dependencies | Validation |
|---|---|---|---|---|
| `cube/model/cubes/reference/base_dates.yml` | Date role / `dim_ngay` | Thêm title/description rõ cho date, year, quarter, month, ISO week; giữ PK hidden | Không | PK; technical dates không vào public result |
| `cube/model/cubes/reference/base_patient_geographies.yml` | Patient geography role / `dim_dia_ly` | Title tiếng Việt; mô tả role cư trú và unknown completeness | Không | PK; alias không trùng organization role |
| `cube/model/cubes/reference/base_organization_geographies.yml` | Organization geography role / `dim_dia_ly` | Title tiếng Việt; mô tả role cơ sở | Không | PK; path deterministic |
| `cube/model/cubes/organization/base_organizations.yml` | Organization / `dim_to_chuc` | Title/description cho name/type; không expose snapshot measures | Geography many-to-one | Join geography không đổi entity count |
| `cube/model/cubes/organization/base_providers.yml` | Provider / `dim_nhan_vien` | Thêm `providerName` từ `ten_nhan_vien`; title/description cho name/gender/specialty | Không thêm provider -> organization | PK; provider name map đúng DDL |
| `cube/model/cubes/insurance/base_payers.yml` | Payer / `dim_bao_hiem` | Title/description/unit context; không biến snapshot amounts thành measures | Không | PK; unknown payer retained |
| `cube/model/cubes/encounter/base_encounter_types.yml` | Encounter type / `dim_loai_kham` | Known-value descriptions cho class/group/flags | Không | Class seed and flags reconcile |
| `cube/model/cubes/clinical/base_diagnosis_concepts.yml` | Diagnosis/reason concept / `dim_chan_doan` | Phân biệt code system/domain/classification provenance; title đầy đủ | Không | Composite business uniqueness |
| `cube/model/cubes/medication/base_medications.yml` | Medication concept / `dim_thuoc` | Mô tả nullable enrichment; title cho code/name/group/ingredient | Không | Không đoán giá trị enrichment |
| `cube/model/cubes/clinical/base_observation_types.yml` | Observation concept / `dim_quan_sat` | Nêu code thường là LOINC nhưng không hard-code | Không | PK; code system exposed |
| `cube/model/cubes/clinical/base_procedure_types.yml` | Procedure concept / `dim_thu_thuat` | Nêu procedure không đồng nghĩa surgery | Không | PK; reason concept vẫn role riêng |

### `cube/model/cubes/patient/base_patients.yml`

Purpose/source/grain: population entity trên `product.dim_benh_nhan`, một business patient.

Thay đổi:

- Giữ `patientKey` hidden PK và demographic dimensions.
- Thêm title tiếng Việt cho mọi member.
- `patientCount`: native filtered count hoặc fan-out-safe equivalent, loại `bn_sk <= 0`.
- `deceasedPatientCount`: native conditional aggregate từ `co_ghi_nhan_tu_vong`.
- `deceasedRate`: calculated measure từ hai count measures, zero denominator trả `NULL`, ratio `0..1`.
- Thêm `format` và `meta.ai_context/common_questions` cho cả ba measures.
- Không thêm patient name/address/UUID vì không phục vụ câu hỏi tổng hợp, không phải vì permission.

Validation:

- Hai base counts reconcile độc lập.
- Ratio bằng numerator/denominator và xử lý zero denominator.
- Birth date/geography breakdown giữ nguyên total population.

### Encounter Cubes

#### `cube/model/cubes/encounter/base_encounters.yml`

Purpose/source/grain: metric owner của một encounter trên `product.fact_luot_kham`.

Aggregate refactor:

| Measure | Kiểu v2 | Row expression/base measures |
|---|---|---|
| `encounterCount` | `sum` | `so_luot_kham` |
| `uniqueEncounterPatients` | `count_distinct` | Patient key hợp lệ |
| `newPatientCount` | `count_distinct` | Patient key khi `la_luot_dau` |
| `returningPatientCount` | `count_distinct` | Patient key khi không phải lượt đầu |
| Ba encounter class counts | `sum` | Conditional row flag theo type lookup |
| `averageEncounterDurationMinutes` | `avg` | `thoi_gian_kham_phut` |
| `averageLengthOfStayDays` | `avg` | Conditional `so_ngay_nam_vien` cho inpatient |
| Bốn cost totals | `sum` | Các cột cost ở encounter fact |
| `averageEncounterClaimCost` | `avg` | `tong_chi_phi_claim` |
| `encountersPerPatient` | calculated `number` | encounter count / unique patients |
| `encounterCoverageRate` | calculated `number` | payer coverage / claim cost |
| `encounterClaimCostPerPatient` | calculated `number` | claim cost / unique patients |

Rules:

- `number` không chứa SQL aggregate lặp lại nếu đã có base measure.
- Ratios dùng `NULLIF` hoặc Cube-safe equivalent.
- Cost format USD; durations nêu minutes/days; counts nêu entity.
- Mọi measure có title, full description, AI context và common questions.
- Năm segments có title/description và business predicate.
- Joins giữ nguyên năm many-to-one paths.

Validation:

- Reconcile 17 measures tổng và selected month/type/organization contexts.
- Test từng many-to-one path không làm đổi total.
- Test distinct patient non-additivity qua nhiều tháng.
- Test first + returning semantics, không giả định hai distinct sets cộng được thành unique patients.

#### `cube/model/cubes/encounter/base_encounter_contexts.yml`

Purpose: dimension-only role cho clinical events.

Thay đổi:

- Giữ zero measures và không join patient/payer.
- Thêm title/description cho context times.
- Cho phép provider name/specialty và organization/type qua existing joins.
- Không thêm logic permission.

Validation:

- Static assertion zero measures.
- Clinical totals giữ nguyên khi không chọn context dimensions.
- Linked-context breakdown có bucket unmatched/unknown đúng expected SQL.

### Clinical Event Cubes

| File | Metric refactor | Segments | Join rules | Validation |
|---|---|---|---|---|
| `clinical/base_condition_events.yml` | Native sums/distinct/avg; pair distinct dùng row-level composite; hai ratios tham chiếu base measures | 4 segments có title/description | Patient, diagnosis, context only | Disease filters, cutoff metrics, pair count, linked denominator |
| `medication/base_medication_events.yml` | Native event/dispense/cost sums, patient distinct, duration/cost avg; ratios dùng base measures | 2 segments có title/description | Patient, medication, payer, reason, context | Không gọi event là đơn; active/cost/linked metrics reconcile |
| `clinical/base_observation_events.yml` | Native event/lab sums, patient distinct, numeric avg/min/max; linked ratios dùng base measures | 5 segments có title/description | Patient, type, context | Numeric measures reconcile theo code + unit + type |
| `clinical/base_procedure_events.yml` | Native event/cost sums, patient distinct, duration/cost avg; ratios dùng base measures | 3 segments có title/description | Patient, type, reason, context | Procedure vs surgery wording; linked/inpatient/outpatient checks |

Common rules:

- Event measures giữ owner grain; không include encounter measures.
- Distinct patient and distinct linked encounter are explicit base measures nếu cần làm denominator.
- Có thể giữ denominator measures internal nếu chỉ phục vụ calculated measure.
- Internal helper measures vẫn cần description và AI metadata chỉ khi public; validator phân biệt helper/public exposure.
- Technical IDs/hashes không expose.

## 6. Join Implementation Plan

1. Validate all dimension PKs and fact FKs from product quality SQL.
2. Keep all existing fact-to-dimension relationships `many_to_one`.
3. Do not add any reverse dimension-to-fact joins.
4. Do not add `BaseProviders -> BaseOrganizations`.
5. Do not add `BaseEncounterContexts -> BasePatients`.
6. Add provider name through existing provider paths only.
7. For every public `join_path`, add one source SQL comparison and one total-preservation test where applicable.
8. For optional context paths, explicitly test unmatched rows rather than silently dropping them.

## 7. View File Plan

| File/View | Root grain | Public surface changes | AI context | Tests |
|---|---|---|---|---|
| `views/patient/patient_population.yml` / `PatientPopulation` | Patient | Titles/formats; exact allowlist | Population vs patients served; birth date semantics | Total + geography/birth cohort |
| `views/encounter/encounter_analytics.yml` / `EncounterAnalytics` | Encounter | Add provider name; segment descriptions; exact allowlist | Visits vs patients; new/returning scope; default start time | Every join path + month/type/provider |
| `views/encounter/encounter_cost_analytics.yml` / `EncounterCostAnalytics` | Encounter | Cost formats; provider optional if useful; exact allowlist | Encounter cost only; rate 0..1 | Numerator/denominator/ratio by payer/type |
| `views/clinical/disease_analytics.yml` / `DiseaseAnalytics` | Condition event | Add provider name via context; exact allowlist | Condition vs disease; active/chronic cutoff | Disease filters + context preservation |
| `views/medication/medication_analytics.yml` / `MedicationAnalytics` | Medication row | Add provider name via context; exact allowlist | Row/lần kê, not prescription header | Cost, payer, reason and context paths |
| `views/clinical/observation_analytics.yml` / `ObservationAnalytics` | Observation | Add provider name via context; exact allowlist | Lab vs all observations; code/unit rule | Code/unit numeric reconciliation |
| `views/clinical/procedure_analytics.yml` / `ProcedureAnalytics` | Procedure event | Add provider name via context; exact allowlist | Procedure not surgery; reason role | Cost/duration/context paths |
| `views/organization/hospital_performance.yml` / `HospitalPerformance` | Encounter | Add provider name and specialty; exact allowlist | Organization path direct; no bed/readmission | Organization/provider totals and LOS |

View rules:

- Một root grain duy nhất.
- Không include `*`.
- Aliases bắt buộc cho patient/organization geography roles.
- Không expose surrogate key, UUID hoặc source hash.
- Every effective public member có title và description.
- View AI context nêu default date, preferred measures và unsupported interpretation.

## 8. AI Metadata Plan

Mỗi public measure phải có:

```yaml
title: <tên tiếng Việt>
description: <entity + inclusion/exclusion + unit/time semantics>
format: <number/currency/percent phù hợp>
meta:
  ai_context: <hướng dẫn chọn metric và cảnh báo nhầm lẫn>
  common_questions:
    - <ít nhất một câu hỏi tiếng Việt>
```

Mỗi view phải có AI context gồm:

- use cases được phép;
- metric ưu tiên cho cụm từ phổ biến;
- default time dimension;
- các member gần nghĩa cần phân biệt;
- giới hạn nguồn dữ liệu;
- cấm cộng chéo cost/fact khi liên quan.

## 9. Permission Và Access Policies

Không triển khai. Công việc cụ thể:

- Xóa `queryRewrite` đang chặn direct `Base*` query khỏi `cube/cube.js` vì `public: false` đã đủ cho model curation.
- Không thêm `access_policy`, `securityContext`, masking hoặc row filter.
- Không thêm test permission/access.
- JWT test token chỉ dùng để gọi API trong môi trường Cube có API secret; không mang business authorization claim.

## 10. Pre-Aggregations

Không tạo pre-aggregation. Ghi rõ `DEFERRED` trong docs. Không thêm Cube Store service. Chỉ đánh giá lại sau khi có query frequency, latency, concurrency và freshness SLA.

## 11. Metadata File Plan

### `metadata/metric_catalog.yml`

- Giữ 57 public metric contracts.
- Group-level inheritance được validator resolve, không xem là field bị thiếu.
- Mỗi metric có member, definition, aggregation, additivity, numerator/denominator nếu ratio, unit/range, default time, aliases, valid dimensions, invalid operations, warning và evidence.
- Contract member phải map đúng exact public view member.

### `metadata/dimension_catalog.yml`

- Chuyển từ danh sách mô tả ngắn sang contract có `name`, `member`, `owner_entity`, `source`, `source_field_or_path`, `type`, `role`, `aliases`, `time_semantics`, `valid_use`, `warning`, `evidence`.
- Bao phủ mọi dimension và segment công khai, không chỉ subset.

### `metadata/question_examples.yml`

- Tối thiểu 32 supported examples: ít nhất ba cho mỗi view và các edge cases rate/distinct/unit.
- Mỗi example có measures, dimensions, filters, time dimension/granularity, order/limit và expected semantic note.
- Giữ unsupported questions với reason và upstream requirement.

## 12. Test Plan

### Static Contract Tests

Update `scripts/validate_semantic_models.py` và thêm `tests/test_semantic_contracts.py`:

1. Parse toàn bộ YAML và kiểm tra duplicate names.
2. Validate 18 cubes, 8 views và exact inventory từ `expected_members.yml`.
3. Mỗi cube có description, PK và relationship hợp lệ.
4. Mỗi dimension/measure/segment có description; public source member có title.
5. Mỗi public measure có AI context/common questions/format phù hợp.
6. Mỗi view có một root grain và valid deterministic join paths.
7. `BaseEncounterContexts` không có measure và không join patient.
8. Không có fact-to-fact join hoặc multi-root view.
9. Catalog members và question members tồn tại.
10. Ratio contracts có numerator, denominator, zero behavior và non-additive classification.
11. Không có access-policy keys trong demo models.
12. Documentation member references không stale.

### Source Reconciliation SQL

Update `tests/semantic/phase1_reconciliation.sql`:

- Reconcile all base totals.
- Emit numerator và denominator cho mọi ratio.
- Add selected monthly, type, payer, organization, code/unit contexts.
- Return stable machine-readable rows: test id, member, filter context, expected value.
- Include null/zero-denominator fixtures where source data permits; otherwise static SQL expression test.

### API Integration Tests

Update `tests/test_cube_queries.py`:

- Exact public model/member contract from `/meta`.
- All reconciliation cases, không chỉ total member.
- Every public join path total preservation.
- Optional relationship unmatched behavior.
- Every fact default time dimension at day/month granularity.
- Distinct patient behavior across multiple periods.
- Ratio numerator, denominator, final value và zero behavior.
- Observation numeric values grouped and reconciled by code + unit + value type.
- Provider name queries in encounter/hospital/clinical views.
- No permission assertions.

## 13. Example Queries

Add `examples/rest/phase1_queries.json` with validated payloads for:

1. Population by gender and residential state.
2. Encounters and distinct patients by month.
3. New vs returning patients with semantic warning.
4. Encounter coverage rate by payer and type.
5. Top diseases by unique patients.
6. Active/chronic diseases at cutoff.
7. Medication cost and dispenses by medication.
8. Laboratory observations by code/unit.
9. Numeric observation trend for one code/unit.
10. Procedure cost by organization/provider.
11. Hospital encounter volume and LOS.
12. Unsupported examples with explanation, not executable payload.

## 14. Documentation Tasks

| File | Update |
|---|---|
| `docs/semantic-layer.md` | Architecture v2, aggregate policy, rate range, graph, view boundaries, no-permission scope |
| `docs/metric-catalog.md` | Render all 57 metrics with formula, additivity, unit/range, date and warning |
| `docs/cube-setup.md` | Static check, user-run Docker/product/quality/API verification commands |
| `docs/cube-core-user-guide.md` | Provider dimensions, exact rate interpretation, numeric observation workflow |
| `README.md` | Link v2 analysis/plan, supported views, verification order and demo limitations |
| Old Phase 1 design/plan | Mark superseded by v2; preserve as historical evidence |

## 15. Risks And Assumptions

| Risk | Response |
|---|---|
| v1.7.18 syntax differs from current online docs | Runtime compile on pinned image is mandatory |
| Rate range change breaks previous expected values | Review gate must approve; update SQL/tests/docs atomically |
| Native aggregate refactor changes generated SQL | Reconcile each metric and join context before acceptance |
| Provider name has high cardinality | Limit exposure to relevant views; no pre-aggregation |
| Product runtime quality unknown | Do not declare done until user runs approved quality commands |
| Clinical context has unknown keys | Test totals and unknown bucket explicitly |
| Metric catalog and YAML drift | Static bidirectional contract validation |
| Documentation becomes stale again | Validate member references in tests |

## 16. Definition Of Done

Phase 1 v2 chỉ hoàn tất khi:

- [x] Exact plan này đã được duyệt.
- [x] 18 base cubes và 8 views compile trên `cubejs/cube:v1.7.18`.
- [x] 57 public metrics có contract, title, description, format và AI metadata.
- [x] Mọi public dimension/segment có title và description.
- [x] Aggregate measures dùng native type khi phù hợp; calculated measures tham chiếu base measures.
- [x] Mọi ratio reconcile numerator/denominator và zero behavior.
- [ ] Product quality checks pass.
- [x] Source reconciliation pass ở total và representative filtered contexts.
- [x] Join/fan-out/time/distinct/unit tests pass.
- [x] Exact public surface match allowlist.
- [ ] 12 REST examples chạy được hoặc được đánh dấu unsupported rõ.
- [x] Permission/access policy không xuất hiện trong demo implementation.
- [x] Pre-aggregations vẫn deferred và không được thêm thiếu bằng chứng.
- [x] Docs và catalogs không có stale member references trong bộ tài liệu authoritative v2.

## 17. Review Gate

`APPROVED_AND_IMPLEMENTED_STATIC_RUNTIME_PENDING`

Kế hoạch và chuẩn rate `0..1` đã được phê duyệt. Runtime Definition of Done còn phụ thuộc product quality, Cube compile và integration reconciliation do người dùng chủ động chạy.
