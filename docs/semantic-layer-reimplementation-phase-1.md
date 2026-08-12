# Phân Tích Semantic Cho Lần Triển Khai Lại Phase 1

## Trạng Thái

- Phiên bản phân tích: `2.0`.
- Ngày đánh giá: `2026-08-11`.
- Phạm vi: Cube Core trên 11 dimension và 5 fact thuộc schema `product`.
- Trạng thái gate: `IMPLEMENTED_RUNTIME_INTEGRATION_PASSED_PRODUCT_QUALITY_NOT_RERUN`.
- Phạm vi demo không gồm permission, access policy, row-level security, masking hoặc tenant context.
- `public: false` của base cube vẫn được giữ như ranh giới curation; đây không phải thiết kế phân quyền.
- Kế hoạch v2 đã được phê duyệt; rate contract được chốt là ratio `0..1`.

## 1. Input Inventory

### Bằng Chứng Có Sẵn

| Nguồn | Nội dung sử dụng | Trạng thái |
|---|---|---|
| `db/product/04_create_dim_tables.sql` | DDL, khóa và logic nạp 11 dimension | `CONFIRMED` |
| `db/product/05_create_fact_tables.sql` | DDL, khóa, FK và logic nạp 5 fact | `CONFIRMED` |
| `db/product/06_quality_checks.sql` | Quality contract của product | `CONFIRMED` về rule, `UNKNOWN` về kết quả lần chạy hiện tại |
| `docs/synthea_analysis.md` | Profiling và giới hạn của 18 file CSV | `CONFIRMED` theo tài liệu profiling |
| `docs/relational_schema_design.md` | Mô hình source -> stg | `CONFIRMED` về thiết kế |
| `docs/analytical-star-schema-design.md` | Grain, star schema và metric nghiệp vụ | `CONFIRMED` về thiết kế |
| `docs/erd.md` | Quan hệ logic và cardinality | `CONFIRMED` về thiết kế |
| `docs/semantic-layer-design-phase-1.md` | Semantic IR và registries của lần thiết kế đầu | `CONFIRMED` về ý định, có nội dung stale |
| `docs/cube-implementation-plan-phase-1.md` | Kế hoạch triển khai đầu tiên | `CONFIRMED` về ý định, không còn phản ánh đúng hiện trạng |
| `cube/model/**/*.yml` | 18 base cubes, 8 public views, 57 measures | `CONFIRMED` về code hiện tại |
| `metadata/*.yml` | 57 metric contracts, 54 dimension entries, 15 câu hỏi | `CONFIRMED` về artefact hiện tại |
| `tests/semantic/*`, `tests/test_cube_queries.py` | Static contract và integration reconciliation | `CONFIRMED` về test hiện tại |
| Cube official documentation | Kiểu measure, calculated measure, view `join_path`, title/description/format | `CONFIRMED` tại thời điểm đánh giá |

### Khoảng Trống Hiện Tại

| ID | Khoảng trống | Bằng chứng | Mức ảnh hưởng |
|---|---|---|---|
| G001 | 57/57 measures thiếu `meta.ai_context` và `common_questions` | Static audit YAML | Cao cho AI discovery |
| G002 | 19/19 segments thiếu description | Static audit YAML | Cao cho public metadata |
| G003 | Chỉ 51/253 public include occurrences có title tường minh | Static audit view | Trung bình cho Playground/BI |
| G004 | 19 public segment occurrences không có effective description | Static audit view | Cao cho semantic contract |
| G005 | Nhiều count/sum/distinct/filtered average dùng aggregate SQL với `type: number` | 6 metric-owning cubes | Cao cho tính rõ ràng và aggregate awareness |
| G006 | Ratio lặp lại SQL numerator/denominator thay vì tham chiếu base measures | 12 ratio-like measures | Cao cho maintainability và testability |
| G007 | Tỷ lệ đang trả percentage points nhưng chưa có format/range contract thống nhất | 3 rate measures | Cao cho consumer interpretation |
| G008 | `dimension_catalog.yml` chưa phải contract đầy đủ và thiếu evidence/source/time usage | 54 entries hiện tại | Trung bình |
| G009 | `expected_members.yml` chỉ kiểm tra subset, không khóa exact public surface | Test audit | Cao cho regression |
| G010 | Join stability chỉ test 6 cặp, chưa phủ mọi public join path | Integration test audit | Cao |
| G011 | Time test chỉ phủ encounter month | Integration test audit | Trung bình |
| G012 | Test observation chỉ chạy query có code/unit, không reconcile numeric result | Integration test audit | Cao |
| G013 | `cube.js` chặn `Base*` bằng `queryRewrite` dù base cubes đã `public: false` | Config audit | Thấp, thừa trong demo |
| G014 | Hai member reference cũ dùng model `Patients` và `Encounters` còn trong docs | Documentation audit | Trung bình |
| G015 | Provider name bị loại chủ yếu vì PII-like concern của kế hoạch cũ | Model/plan audit | Trung bình; permission đã ra khỏi scope |
| G016 | Chưa có bằng chứng runtime mới cho product quality, Cube compile và API tests | Không chạy Docker/psql trong phiên này | Chặn release, không chặn kế hoạch |

## 2. Source Catalog

| Source | Loại | Grain | PK | Default time | Metric owner |
|---|---|---|---|---|---|
| `product.dim_benh_nhan` | Entity dimension | Một dòng cho một bệnh nhân hoặc technical member | `bn_sk` | Không có default time | Population |
| `product.dim_ngay` | Conformed date | Một ngày hoặc technical member | `ngay_sk` | `ngay_day_du` | Không |
| `product.dim_dia_ly` | Conformed geography | Một tổ hợp địa lý | `dia_ly_sk` | Không | Không |
| `product.dim_to_chuc` | Entity dimension | Một tổ chức | `to_chuc_sk` | Không | Không |
| `product.dim_nhan_vien` | Entity dimension | Một provider | `nhan_vien_sk` | Không | Không |
| `product.dim_bao_hiem` | Entity dimension | Một payer | `bao_hiem_sk` | Không | Không |
| `product.dim_loai_kham` | Reference dimension | Một encounter class | `loai_kham_sk` | Không | Không |
| `product.dim_chan_doan` | Clinical concept | Một system + code + domain | `chan_doan_sk` | Không | Không |
| `product.dim_thuoc` | Clinical concept | Một medication concept | `thuoc_sk` | Không | Không |
| `product.dim_quan_sat` | Clinical concept | Một observation concept | `quan_sat_sk` | Không | Không |
| `product.dim_thu_thuat` | Clinical concept | Một procedure concept | `thu_thuat_sk` | Không | Không |
| `product.fact_luot_kham` | Event fact | Một encounter | `luot_kham_sk` | `thoi_diem_bat_dau` | Encounter volume, duration, cost |
| `product.fact_chan_doan` | Clinical event fact | Một condition event | `cd_sk` | Ngày bắt đầu condition | Diagnosis/disease |
| `product.fact_ke_don_thuoc` | Clinical event fact | Một dòng thuốc được kê | `ke_don_sk` | `thoi_diem_bat_dau` | Medication utilization/cost |
| `product.fact_quan_sat` | Clinical event fact | Một observation tại một thời điểm | `quan_sat_event_sk` | `thoi_diem_do` | Observation/lab/value |
| `product.fact_thu_thuat` | Clinical event fact | Một procedure event | `thu_thuat_event_sk` | `thoi_diem_bat_dau` | Procedure utilization/cost |

## 3. Grain Registry

| Entity | Grain | Evidence | Confidence | Điều kiện triển khai |
|---|---|---|---|---|
| Patient | Một business patient | PK, unique UUID, technical members `0/-1` | `CONFIRMED` | Mọi population measure loại `bn_sk <= 0` |
| Encounter | Một encounter | PK, unique UUID, row flag `so_luot_kham` | `CONFIRMED` | Reconcile PK/row count runtime |
| Encounter context | Một encounter, dimension-only role | Cùng source encounter | `CONFIRMED` | Không có measure, không join patient |
| Condition event | Một source condition row | PK và unique source hash | `CONFIRMED` | Không đồng nhất event count với unique disease |
| Medication event | Một prescribed medication row | PK và unique source hash | `CONFIRMED` | Không gọi là prescription/order header |
| Observation event | Một measurement/result row | PK và unique source hash | `CONFIRMED` | Numeric aggregate cần cùng code + unit |
| Procedure event | Một source procedure row | PK và unique source hash | `CONFIRMED` | Procedure không mặc định là surgery |

Không có blocking unknown về grain trong phạm vi Phase 1.

## 4. Entity Classification

| Nhóm | Entities |
|---|---|
| Entity master | Patient, organization, provider, payer |
| Conformed/reference dimension | Date, geography, encounter type |
| Clinical concept dimension | Diagnosis, medication, observation type, procedure type |
| Event fact | Encounter |
| Clinical event fact | Condition, medication, observation, procedure |
| Role dimension | Encounter context, patient geography, organization geography |

## 5. Key Registry

| Cube | Primary key | Business/source key | Evidence | Rule |
|---|---|---|---|---|
| `BasePatients` | `bn_sk` | `benh_nhan_id` | `CONFIRMED` | Filter technical members trong measures |
| `BaseDates` | `ngay_sk` | `ngay_day_du` | `CONFIRMED` | Không expose `0/-1` như ngày thật |
| Hai geography role cubes | `dia_ly_sk` | Tổ hợp địa lý | `CONFIRMED` | Hai role độc lập để tránh path ambiguity |
| `BaseOrganizations` | `to_chuc_sk` | `to_chuc_id` | `CONFIRMED` | Join trực tiếp từ encounter |
| `BaseProviders` | `nhan_vien_sk` | `nhan_vien_id` | `CONFIRMED` | Không dùng provider -> organization trong graph Phase 1 |
| `BasePayers` | `bao_hiem_sk` | `bh_id` | `CONFIRMED` | Không dùng snapshot fields làm measure |
| `BaseEncounterTypes` | `loai_kham_sk` | `ma_loai_kham` | `CONFIRMED` | Unknown member vẫn là dimension value |
| Clinical concept cubes | Surrogate `*_sk` | System + code/domain | `CONFIRMED` | Không dùng nullable `kn_id` làm PK |
| `BaseEncounters` | `luot_kham_sk` | `luot_kham_id` | `CONFIRMED` | Một row flag bằng một encounter |
| `BaseEncounterContexts` | `luot_kham_sk` | `luot_kham_id` | `CONFIRMED` | Cùng source, không sở hữu measures |
| Bốn clinical event cubes | Event surrogate key | `hash_nguon` | `CONFIRMED` | Hash chỉ internal/audit |

## 6. Relationship Registry

| From | To | Cardinality | Optionality | Business meaning | Evidence |
|---|---|---|---|---|---|
| Encounter | Patient | many-to-one | Mandatory business row | Bệnh nhân của encounter | `CONFIRMED` |
| Encounter | Organization | many-to-one | Unknown member có thể dùng | Cơ sở gắn trực tiếp với encounter | `CONFIRMED` |
| Encounter | Provider | many-to-one | Unknown member có thể dùng | Provider gắn với encounter | `CONFIRMED` |
| Encounter | Payer | many-to-one | Unknown member có thể dùng | Payer của encounter | `CONFIRMED` |
| Encounter | Encounter type | many-to-one | Mandatory | Phân loại encounter | `CONFIRMED` |
| Patient | Patient geography | many-to-one | Unknown member có thể dùng | Nơi cư trú | `CONFIRMED` |
| Patient | Birth date | many-to-one | Unknown member có thể dùng | Ngày sinh | `CONFIRMED` |
| Organization | Organization geography | many-to-one | Unknown member có thể dùng | Địa lý cơ sở | `CONFIRMED` |
| Condition | Patient/diagnosis/context | many-to-one | Context có thể thiếu | Chủ thể, concept, encounter liên kết | `CONFIRMED`/context `INFERRED` cần runtime test |
| Medication | Patient/medication/payer/reason/context | many-to-one | Payer/reason/context có thể unknown | Ngữ cảnh của lần kê | `CONFIRMED` |
| Observation | Patient/type/context | many-to-one | Context có thể thiếu | Chủ thể, loại observation, encounter liên kết | `CONFIRMED` |
| Procedure | Patient/type/reason/context | many-to-one | Reason/context có thể unknown | Ngữ cảnh procedure | `CONFIRMED` |

## 7. Fan-Out Risk Registry

| ID | Risk path | Mức | Metrics | Mitigation v2 | Status |
|---|---|---|---|---|---|
| F001 | Patient -> hai fact bất kỳ | Cao | Mọi count/sum | Không định nghĩa reverse fact joins; không universal view | `CLOSED_BY_DESIGN` |
| F002 | Encounter -> nhiều clinical facts | Cao | Encounter cost và clinical counts | Clinical facts chỉ dùng dimension-only encounter context | `CLOSED_BY_DESIGN` |
| F003 | Event -> patient trực tiếp và qua encounter | Trung bình | Clinical counts theo demographic | Context cube không join patient | `CLOSED_BY_DESIGN` |
| F004 | Encounter -> organization trực tiếp và qua provider | Trung bình | Hospital/provider breakdown | Không join provider -> organization | `CLOSED_BY_DESIGN` |
| F005 | Patient geography và organization geography | Trung bình | Regional breakdown | Hai role cubes và alias rõ | `CLOSED_BY_DESIGN` |
| F006 | Aggregate SQL trong `type: number` | Trung bình | Filtered count/sum và distinct | Dùng native `sum`, `count_distinct`, `avg`; `number` chỉ cho calculated measure | `OPEN_FOR_REIMPLEMENTATION` |
| F007 | Numeric observations khác code/unit | Cao | Avg/min/max | View AI context, metadata warning, grouped reconciliation | `OPEN_GOVERNANCE` |
| F008 | Event có `luot_kham_sk = 0` | Trung bình | Per-linked-encounter ratios | Numerator và denominator cùng filter `> 0` | `CLOSED_BY_FORMULA` |

## 8. Business Question Inventory

| Domain/View | Câu hỏi được hỗ trợ | Câu hỏi không được suy diễn |
|---|---|---|
| `PatientPopulation` | Population, tử vong được ghi nhận, demographic, khu vực | Tỷ lệ tử vong quy thuộc bệnh viện, tuổi hiện tại chưa materialize |
| `EncounterAnalytics` | Encounter volume, distinct patients served, new/returning in loaded history, type, provider, time, duration | Readmission 30 ngày, department/ward |
| `EncounterCostAnalytics` | Claim cost, payer coverage, out-of-pocket theo encounter dimensions | Tổng chi phí y tế cộng chéo fact |
| `DiseaseAnalytics` | Condition/disease/chronic counts, patient reach, duration, trend | Co-morbidity pair nếu chưa có bridge/aggregate |
| `MedicationAnalytics` | Medication rows, patients, dispenses, duration, medication cost | Số prescription headers, co-prescription pair |
| `ObservationAnalytics` | Observation/lab/vital/survey counts và numeric summaries | Abnormal rate; numeric aggregate không cùng code/unit |
| `ProcedureAnalytics` | Procedure volume, patient reach, duration, cost | Treatment success/outcome |
| `HospitalPerformance` | Encounter utilization, LOS và encounter cost theo organization/provider | Bed occupancy, department performance, readmission |

## 9. Metric Catalog

57 metric contracts hiện có tiếp tục là danh sách metric Phase 1. Lần triển khai lại chuẩn hóa mọi contract theo các rule sau:

| Nhóm | Cube owner | Base aggregate | Calculated measures |
|---|---|---|---|
| Population | `BasePatients` | Patient count, deceased count | Deceased rate |
| Encounter | `BaseEncounters` | Counts, distinct patients, filtered counts, duration/cost sums | Encounters per patient, coverage rate, claim cost per patient |
| Disease | `BaseConditionEvents` | Event sums, distinct patients/pairs, filtered averages | Diseases per disease patient, diagnoses per linked encounter |
| Medication | `BaseMedicationEvents` | Event/dispense/cost sums, patient distinct, duration average | Events per patient/linked encounter |
| Observation | `BaseObservationEvents` | Event/lab sums, distinct patients, numeric avg/min/max | Per-linked-encounter metrics |
| Procedure | `BaseProcedureEvents` | Event/cost sums, distinct patients, duration/cost average | Per-patient/linked-encounter metrics |

Metric rules bắt buộc:

1. `sum`, `avg`, `min`, `max`, `count_distinct` dùng native measure type khi biểu thức đầu vào là row-level expression.
2. `number` chỉ dùng cho calculated measure tham chiếu các base measures hoặc aggregate expression thật sự không biểu diễn được bằng native type.
3. Mọi ratio khai báo numerator, denominator, zero-denominator behavior và additivity trong metadata.
4. Rate chuẩn hóa về ratio `0..1` và dùng `format: percent_2`; đây là thay đổi contract cần review.
5. Cost dùng USD, không cộng cost từ hai fact khác nhau.
6. Distinct patient metric là non-additive qua time bucket độc lập.
7. Active/chronic metric chỉ có nghĩa tại `dataCutoffDate` của product.

## 10. Dimension Catalog

Dimension contract v2 phải có: member, title tiếng Việt, definition, owner/source, source field hoặc join path, type, role, aliases, known values nếu có, time semantics, valid use, warning và evidence.

Các time roles không được nhập nhằng:

| Time member | Ý nghĩa | Dùng cho |
|---|---|---|
| `encounterStartAt` | Bắt đầu encounter | Encounter trend mặc định |
| `encounterEndAt` | Kết thúc encounter | Phân tích discharge/end timing |
| `conditionStartDate` | Bắt đầu condition | Disease trend mặc định |
| `conditionEndDate` | Kết thúc condition | Resolved condition timing |
| `dataCutoffDate` | Ngày chốt logic active/chronic | Snapshot interpretation, không phải event date |
| `medicationStartAt` | Bắt đầu medication row | Medication trend mặc định |
| `measuredAt` | Thời điểm observation | Observation trend mặc định |
| `procedureStartAt` | Bắt đầu procedure | Procedure trend mặc định |
| `birthDate` | Ngày sinh | Population cohort, không phải activity date |

## 11. Semantic IR

```yaml
semantic_model:
  version: 2
  scope: product_phase_1_demo
  status: READY_FOR_IMPLEMENTATION_PLAN
  entities:
    patient: {source: product.dim_benh_nhan, grain: one_row_per_patient, pk: bn_sk}
    encounter: {source: product.fact_luot_kham, grain: one_row_per_encounter, pk: luot_kham_sk}
    condition_event: {source: product.fact_chan_doan, grain: one_row_per_condition_event, pk: cd_sk}
    medication_event: {source: product.fact_ke_don_thuoc, grain: one_row_per_medication_row, pk: ke_don_sk}
    observation_event: {source: product.fact_quan_sat, grain: one_row_per_observation, pk: quan_sat_event_sk}
    procedure_event: {source: product.fact_thu_thuat, grain: one_row_per_procedure, pk: thu_thuat_event_sk}
  relationship_policy:
    fact_to_fact_joins: forbidden
    clinical_to_encounter: dimension_only_context
    clinical_to_patient: direct_many_to_one
    organization_for_encounter: direct_join_only
  measure_policy:
    native_aggregate_first: true
    calculated_measures_reference_base_measures: true
    rates_return_ratio_0_to_1: proposed_for_review
    cross_fact_cost_total: forbidden
  public_surface:
    base_cubes: internal_curation_layer
    views: eight_use_case_oriented_interfaces
  permission_scope: excluded
  pre_aggregations: deferred_until_workload_evidence
```

## 12. Semantic Graph

```text
BasePatientGeographies <- BasePatients <- BaseEncounters -> BaseOrganizations -> BaseOrganizationGeographies
                              ^               |          -> BaseProviders
                              |               |          -> BasePayers
                              |               +----------> BaseEncounterTypes
                              |
                              +-- BaseConditionEvents ----> BaseDiagnosisConcepts
                              |          +---------------> BaseEncounterContexts -> organization/provider/type
                              +-- BaseMedicationEvents ---> medication/payer/reason/context
                              +-- BaseObservationEvents --> observation type/context
                              +-- BaseProcedureEvents ----> procedure type/reason/context
```

Không có cạnh fact-to-fact và không có cạnh `BaseEncounterContexts -> BasePatients`.

## 13. Cube Design Records

| Cube group | Cubes | Trách nhiệm v2 |
|---|---|---|
| Reference roles | Dates, two geographies, encounter types | Dimension-only, title/description đầy đủ, không measure |
| Business entities | Patients, organizations, providers, payers | Entity dimensions; chỉ Patients sở hữu population measures |
| Clinical concepts | Diagnosis, medications, observation types, procedure types | Code/name/classification, không measure |
| Encounter | Encounters, EncounterContexts | Encounter sở hữu measures; context chỉ cung cấp dimensions |
| Clinical events | Condition, medication, observation, procedure events | Mỗi cube giữ một grain và chỉ sở hữu metric của grain đó |

## 14. View Design Records

Giữ 8 views hiện tại vì mỗi view có một root grain và một analytical purpose. Lần triển khai lại không tạo universal view. Provider name được đề xuất thêm vào encounter/hospital và clinical context views vì permission không nằm trong phạm vi demo; patient identifiers/names vẫn không expose vì không cần cho use case tổng hợp.

## 15. AI Context Plan

1. Mỗi view có `meta.ai_context` nêu mục đích, metric ưu tiên, date mặc định và giới hạn.
2. Mỗi measure có `meta.ai_context` và ít nhất một `common_questions`.
3. Similar metrics phải nói rõ khác biệt: patient population vs patients served; condition vs disease; observation vs laboratory; row vs header; encounter cost vs medication/procedure cost.
4. Numeric observation measures phải yêu cầu code + unit tương thích.
5. Member descriptions không dùng câu chung chung như “tổng metric”.

## 16. Permission Scope

Permission/access policy không thuộc Phase 1 demo. Không triển khai:

- `access_policy` trong model;
- security-context row filters;
- member masking;
- tenant/organization authorization;
- `queryRewrite` để mô phỏng quyền truy cập.

Việc chỉ expose curated views là quyết định semantic usability, không được mô tả như authorization boundary.

## 17. Performance Và Pre-Aggregation

Không triển khai pre-aggregation trong lần làm lại này. Dataset hiện tại nhỏ và chưa có workload/query log. Chỉ giữ candidate registry cho encounter monthly, disease monthly, medication monthly và observation daily; mọi candidate ở trạng thái `DEFERRED`.

## 18. Risks Và Assumptions

| ID | Nội dung | Evidence | Xử lý |
|---|---|---|---|
| R001 | Chưa có kết quả quality/runtime mới | `UNKNOWN` | Chạy theo lệnh user ở Stage C verification |
| R002 | Cube `v1.7.18` đã pin nhưng docs online có thể mới hơn | `CONFIRMED` | Compile/test trên chính image pin |
| R003 | Chuyển rate từ 0..100 sang 0..1 là breaking semantic contract | `CONFIRMED` | Chỉ thực hiện sau review plan |
| R004 | Disease/chronic classification phụ thuộc upstream enrichment | `CONFIRMED` | Giữ provenance warning |
| R005 | Observation code có thể có nhiều unit | `CONFIRMED` | Group/reconcile code + unit |
| R006 | Provider name tăng cardinality | `CONFIRMED` | Chỉ expose ở views có use case, không pre-aggregate |
| R007 | Clinical context optional | `CONFIRMED` | Test null/unmatched bucket và total preservation |
| R008 | Cost overlap giữa facts | `CONFIRMED` | Không combined total/view |

## 19. Semantic Readiness Gate

| Check | Kết quả |
|---|---|
| Grain của mọi metric-owning entity rõ | PASS |
| PK được xác định | PASS theo DDL; runtime pending |
| Cardinality của mọi join rõ | PASS |
| Fan-out paths được phân tích | PASS |
| Metric ownership rõ | PASS |
| Distinct entity và non-additivity rõ | PASS |
| Ratio numerator/denominator được thiết kế | PASS |
| Time roles rõ | PASS |
| View scopes theo use case | PASS |
| Permission được loại khỏi scope đúng yêu cầu | PASS |
| Pre-aggregation không che lỗi semantic | PASS |
| Product quality và Cube runtime đã xác minh lại | PENDING_FOR_STAGE_C |

Kết luận: `READY_FOR_IMPLEMENTATION_PLAN`. Không có blocking unknown trong thiết kế Phase 1; runtime verification là điều kiện Definition of Done, không phải lý do phát sinh thêm semantic model.
