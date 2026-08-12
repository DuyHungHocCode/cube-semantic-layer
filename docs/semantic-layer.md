# Cube Semantic Layer

## Kiến trúc

Cube Core `v1.7.18` đọc YAML models dưới `cube/model/`. Thiết kế dùng hai lớp:

```text
product tables
   -> internal Base* cubes (public: false)
   -> curated public views
   -> BI, API và AI consumers
```

Internal cubes sở hữu grain, joins, dimensions, measures và segments. Public views chỉ curate member và join path; không định nghĩa lại metric.

Phase 1 demo không triển khai permission, access policy, masking hoặc tenant context. `public: false`
được dùng để phân tách lớp model nội bộ và public interface, không phải authorization boundary.

## Model Inventory

- 18 internal cubes.
- 8 public views.
- 26 YAML files, một model mỗi file.
- 5 metric-owning fact domains: encounter, condition, medication, observation, procedure.
- 1 population metric owner: patient.

## Grain và Metric Ownership

| Owner | Grain | Metric family |
|---|---|---|
| `BasePatients` | Một bệnh nhân | Population, recorded death |
| `BaseEncounters` | Một encounter | Volume, patient reach, LOS, encounter cost |
| `BaseConditionEvents` | Một condition event | Diagnosis, disease, chronic, duration |
| `BaseMedicationEvents` | Một dòng thuốc được kê | Kê/cấp thuốc, duration, medication cost |
| `BaseObservationEvents` | Một observation | Observation/lab count, numeric values |
| `BaseProcedureEvents` | Một procedure event | Procedure count, duration, cost |

## Join Policy

1. Không join trực tiếp hai metric-bearing facts.
2. Clinical event nối patient trực tiếp để giữ event không có encounter.
3. Clinical event nối `BaseEncounterContexts` để lấy loại khám/cơ sở nhưng không lấy encounter measures.
4. `BaseEncounterContexts` không có measures và không nối patient/payer.
5. Encounter dùng organization trực tiếp; không có provider -> organization join trong phase 1.
6. Địa lý cư trú và địa lý cơ sở là hai role cubes khác tên.
7. Mọi fact-to-dimension join là `many_to_one` và sinh `LEFT JOIN` theo Cube.

## Time Semantics

| View | Default time | Ý nghĩa |
|---|---|---|
| `EncounterAnalytics` | `encounterStartAt` | Thời điểm bắt đầu encounter |
| `DiseaseAnalytics` | `conditionStartDate` | Ngày bắt đầu condition |
| `MedicationAnalytics` | `medicationStartAt` | Thời điểm bắt đầu medication event |
| `ObservationAnalytics` | `measuredAt` | Thời điểm đo/ghi nhận observation |
| `ProcedureAnalytics` | `procedureStartAt` | Thời điểm bắt đầu procedure |

Condition active/chronic và duration phụ thuộc `dataCutoffDate`. Không cộng snapshot metrics qua nhiều cutoff.

## Cost Policy

Chi phí được giữ riêng theo owner:

- Encounter claim/base/coverage/out-of-pocket: `BaseEncounters`.
- Medication cost/coverage: `BaseMedicationEvents`.
- Procedure base cost: `BaseProcedureEvents`.
- Observation không có direct cost.

Không có `totalHealthcareCost` vì các nguồn có thể overlap.

## Aggregate Policy

- Row-level values dùng native `sum`, `avg`, `min`, `max` hoặc `count_distinct` để Cube xử lý aggregate đúng grain.
- `type: number` chỉ dùng cho calculated measure tham chiếu base measures.
- Ratio khai báo numerator và denominator độc lập; denominator bằng 0 trả `NULL`.
- Rate trả ratio `0..1` và dùng `format: percent_2`.
- Distinct count, average và ratio là non-additive.

## Observation Policy

- `observationCount` gồm mọi category.
- `laboratoryObservationCount` chỉ category `laboratory`.
- Avg/min/max numeric chỉ hợp lệ khi cùng observation code, unit và compatible value type.
- Không có `abnormalRate` vì reference ranges chưa được triển khai.

## Visibility

- Base cubes, surrogate keys, UUIDs, hashes và audit IDs đều internal.
- `cube/cube.js` không có query rewrite hoặc permission logic trong demo.
- Patient name/address và exact coordinates không được include vì không cần cho use case tổng hợp.
- Provider name, gender và specialty được công bố qua các view liên quan; specialty không được gọi là khoa.
- Public views có `meta.ai_context` cho các semantic ambiguity quan trọng.

## Validation

`scripts/validate_semantic_models.py` kiểm tra tĩnh:

- Model name uniqueness.
- Đúng 18 cubes và 8 views.
- Mỗi cube có primary key và description.
- Measure/dimension có description.
- Public member có title và description hiệu lực.
- 57 public measures có format, AI context và common questions.
- Join target/cardinality hợp lệ.
- View join path và included member tồn tại.
- Exact public surface được khóa bằng member count và SHA-256 contract.
- Mỗi view chỉ có một root grain.
- Clinical facts không join `BaseEncounters`.
- `BaseEncounterContexts` không có measures.
- Metric ratio có numerator, denominator và zero-denominator contract.
- Demo model không chứa permission/access-policy token.

Runtime reconciliation nằm trong `tests/test_cube_queries.py` và `tests/semantic/phase1_reconciliation.sql`.
