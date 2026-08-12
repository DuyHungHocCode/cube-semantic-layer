# Synthea Cube Analytics

Nền tảng phân tích dữ liệu y tế synthetic theo pipeline:

```text
CSV Synthea -> source -> stg -> product -> Cube Core -> REST/GraphQL/Playground
```

## Phạm vi hiện tại

Product và Cube semantic layer giai đoạn 1 hỗ trợ:

- Bệnh nhân và nhân khẩu học.
- Lượt khám, loại khám, bệnh viện, provider name/specialty và payer.
- Chẩn đoán, disease classification, active/chronic tại ngày chốt.
- Dòng thuốc được kê, số lần cấp, duration và chi phí thuốc.
- Observation, laboratory, vital signs, survey và numeric values.
- Procedure, duration và chi phí procedure.
- Encounter claim cost, payer coverage và out-of-pocket.

Không hỗ trợ ở giai đoạn 1: readmission, patient journey, đồng mắc/đồng kê, abnormal-rate, department/bed capacity, outcome điều trị và tổng chi phí y tế cộng từ nhiều fact.

## Public Views

| View | Mục đích |
|---|---|
| `PatientPopulation` | Population và nhân khẩu học |
| `EncounterAnalytics` | Volume, bệnh nhân được khám, loại khám và LOS |
| `DiseaseAnalytics` | Condition, disease, active/chronic và trend |
| `MedicationAnalytics` | Kê/cấp thuốc, duration và chi phí thuốc |
| `ObservationAnalytics` | Observation, laboratory và numeric values |
| `ProcedureAnalytics` | Procedure volume, duration và cost |
| `HospitalPerformance` | Encounter performance theo cơ sở |
| `EncounterCostAnalytics` | Encounter claim cost, coverage và out-of-pocket |

## Tài liệu

- [Phân tích triển khai lại Phase 1 v2](docs/semantic-layer-reimplementation-phase-1.md)
- [Kế hoạch triển khai Phase 1 v2](docs/cube-implementation-plan-phase-1-v2.md)
- [Thiết kế semantic phase 1 cũ](docs/semantic-layer-design-phase-1.md)
- [Kế hoạch triển khai cũ](docs/cube-implementation-plan-phase-1.md)
- [Kiến trúc semantic layer](docs/semantic-layer.md)
- [Metric catalog](docs/metric-catalog.md)
- [Hướng dẫn Cube](docs/cube-setup.md)
- [Hướng dẫn sử dụng Cube Core](docs/cube-core-user-guide.md)
- [REST query examples](examples/rest/phase1_queries.json)
- [Thiết kế star schema](docs/analytical-star-schema-design.md)

## Kiểm tra tĩnh

Chạy lệnh sau để parse toàn bộ YAML, kiểm tra primary key, join path, member và view contract mà không cần dịch vụ:

```bash
pip install -r requirements.txt
make semantic-static
```

`pip install` cài dependency Python; `make semantic-static` kiểm tra 18 cubes, 8 views, 57 public metrics, AI metadata, exact public member contract và không kết nối database hoặc khởi động Docker.

Các metric rate trả ratio `0..1` và được hiển thị bằng format percent. Phase 1 demo không có permission/access policy hoặc pre-aggregation.

## Chạy hệ thống

Các lệnh thay đổi dịch vụ/database cần được người dùng chủ động chạy theo thứ tự trong [docs/cube-setup.md](docs/cube-setup.md).
