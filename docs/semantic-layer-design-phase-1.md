# Thiết kế Cube Semantic Layer - Giai đoạn 1

> Tài liệu lịch sử của lần thiết kế đầu. Bản v2 authoritative: `semantic-layer-reimplementation-phase-1.md`.
> Rate, provider visibility và implementation state trong tài liệu này có thể không còn phản ánh code hiện tại.

## Trạng thái tài liệu

- Phạm vi: semantic layer trên 11 dimension và 5 fact hiện có trong schema `product`.
- Trạng thái: `READY_WITH_ASSUMPTIONS` cho nhóm chỉ tiêu giai đoạn 1 được liệt kê trong tài liệu này.
- Review gate: chưa sinh Cube model trước khi kế hoạch triển khai được duyệt.
- Cú pháp đề xuất: YAML model, tên cube/view PascalCase, member camelCase, mô tả nghiệp vụ bằng tiếng Việt.
- Nguồn bằng chứng ưu tiên: DDL thực tế trong `db/product/`, sau đó đến tài liệu thiết kế trong `docs/`.

## 1. Input Inventory

### Có sẵn

| Nguồn | Nội dung | Mức bằng chứng |
|---|---|---|
| `db/product/04_create_dim_tables.sql` | DDL và nạp 11 dimension giai đoạn 1 | `CONFIRMED` |
| `db/product/05_create_fact_tables.sql` | DDL và nạp 5 fact giai đoạn 1 | `CONFIRMED` |
| `db/product/06_quality_checks.sql` | Kiểm tra grain, khóa, FK logic, ngày và reconciliation | `CONFIRMED` về rule, `UNKNOWN` về kết quả runtime |
| `docs/synthea_analysis.md` | Profiling 18 file Synthea và giới hạn dữ liệu | `CONFIRMED` theo tài liệu profiling |
| `docs/relational_schema_design.md` | Thiết kế source -> stg -> product | `CONFIRMED` về thiết kế, có một số tên cũ |
| `docs/erd.md` | Quan hệ và cardinality logic | `CONFIRMED` về thiết kế |
| `docs/analytical-star-schema-design.md` | Grain, metric semantics, roadmap product | `CONFIRMED` về thiết kế |
| `cube/cube.js` | Config Cube rỗng | `CONFIRMED` |
| `cube/model/.gitkeep` | Chưa có semantic model | `CONFIRMED` |
| Danh sách câu hỏi trong yêu cầu | 77 nhu cầu phân tích thuộc 9 miền | `CONFIRMED` |

### Thiếu hoặc chưa hoàn chỉnh

| Khoảng trống | Ảnh hưởng | Trạng thái |
|---|---|---|
| Chưa chạy database/quality gate trong phiên thiết kế | Chưa chứng minh dữ liệu thực tế pass PK, FK, row count và reconciliation | `UNKNOWN` |
| Cube dùng image `cubejs/cube:latest` | Chưa khóa phiên bản để xác nhận cú pháp YAML/version-sensitive | `UNKNOWN` |
| Không có kết quả workload/query log | Chưa đủ căn cứ chốt pre-aggregation | `UNKNOWN` |
| Chưa có mart journey/readmission | Chưa tính đúng tái khám theo cửa sổ, tái nhập viện và thời gian giữa lượt khám | `CONFIRMED` là chưa triển khai |
| Chưa có bridge/aggregate đồng mắc và đồng kê | Không được nối trực tiếp các clinical fact để tính cặp | `CONFIRMED` là chưa triển khai |
| `fact_quan_sat.la_bat_thuong` hiện luôn NULL | Chưa tính tỷ lệ kết quả bất thường | `CONFIRMED` |
| Không có prescription header | Không tính số thuốc trung bình trên một đơn thực sự | `CONFIRMED` |
| Không có outcome, bed capacity, transfer disposition | Không tính thành công điều trị, biến chứng, công suất giường, chuyển viện | `CONFIRMED` |

## 2. Source Catalog

### Dimension

| Source | Mục đích | Grain | Khóa chính/nghiệp vụ | Vai trò semantic |
|---|---|---|---|---|
| `product.dim_ngay` | Lịch chuẩn | Một ngày, cộng member `0/-1` | `ngay_sk`, unique `ngay_day_du` | Thuộc tính ngày và ngày sinh |
| `product.dim_dia_ly` | Địa lý dùng chung | Một tổ hợp bang/quận/thành phố/ZIP | `dia_ly_sk` | Khu vực cư trú hoặc cơ sở |
| `product.dim_to_chuc` | Cơ sở y tế | Một tổ chức | `to_chuc_sk`, unique `to_chuc_id` | Bệnh viện/cơ sở phục vụ |
| `product.dim_nhan_vien` | Nhân viên/provider | Một nhân viên | `nhan_vien_sk`, unique `nhan_vien_id` | Chuyên khoa nguồn, không đồng nghĩa khoa |
| `product.dim_bao_hiem` | Đơn vị bảo hiểm | Một payer | `bao_hiem_sk`, unique `bh_id` | Payer của encounter/thuốc |
| `product.dim_loai_kham` | Loại encounter | Một encounter class | `loai_kham_sk`, unique `ma_loai_kham` | Nội trú/ngoại trú/cấp cứu |
| `product.dim_chan_doan` | Concept chẩn đoán/lý do | Một system + code + domain | `chan_doan_sk` | Condition và reason role |
| `product.dim_thuoc` | Concept thuốc | Một concept thuốc | `thuoc_sk` | RxNorm và thuộc tính thuốc |
| `product.dim_quan_sat` | Loại observation | Một concept observation | `quan_sat_sk` | LOINC/loại chỉ số |
| `product.dim_thu_thuat` | Loại procedure | Một concept procedure | `thu_thuat_sk` | SNOMED procedure; không mặc định là phẫu thuật |
| `product.dim_benh_nhan` | Bệnh nhân | Một bệnh nhân, cộng member `0/-1` | `bn_sk`, unique `benh_nhan_id` | Population và nhân khẩu học |

Các trường `*_bao_cao` trong dimension là snapshot/reconciliation. Không công bố chúng như additive measure và không cộng sau khi join vào fact.

### Fact

| Source | Grain | Stable key | Default time | Metric owner |
|---|---|---|---|---|
| `product.fact_luot_kham` | Một encounter | `luot_kham_sk`, unique `luot_kham_id` | `thoi_diem_bat_dau` | Lượt khám, bệnh nhân phục vụ, thời lượng, encounter cost |
| `product.fact_chan_doan` | Một condition event | `cd_sk`, unique `hash_nguon` | Ngày bắt đầu chẩn đoán | Chẩn đoán, bệnh, active/chronic, thời gian bệnh |
| `product.fact_ke_don_thuoc` | Một dòng thuốc được kê | `ke_don_sk`, unique `hash_nguon` | `thoi_diem_bat_dau` | Lần kê, số lần cấp, thời gian và chi phí thuốc |
| `product.fact_quan_sat` | Một observation tại một thời điểm | `quan_sat_event_sk`, unique `hash_nguon` | `thoi_diem_do` | Observation/lab/vital/survey và giá trị số |
| `product.fact_thu_thuat` | Một procedure event | `thu_thuat_event_sk`, unique `hash_nguon` | `thoi_diem_bat_dau` | Procedure, thời gian và chi phí procedure |

## 3. Grain Registry

| Entity | Grain | Evidence | Confidence | Rủi ro |
|---|---|---|---|---|
| Patient | Một dòng cho một bệnh nhân thật trong dimension | PK/unique DDL | `CONFIRMED` | Phải loại member `0/-1` khỏi population count |
| Encounter | Một dòng cho một encounter | PK/unique DDL và `so_luot_kham = 1` | `CONFIRMED` | Chưa xác nhận runtime uniqueness |
| Encounter context | Một dòng cho một encounter, chỉ dùng dimensions | Cùng source `fact_luot_kham` | `CONFIRMED` | Không được sở hữu/expose encounter measures |
| Condition event | Một raw condition event | `hash_nguon` unique | `CONFIRMED` | Một event không đồng nghĩa một bệnh duy nhất trên bệnh nhân |
| Medication event | Một dòng thuốc được kê | `hash_nguon` unique | `CONFIRMED` | Không phải prescription header |
| Observation event | Một observation | `hash_nguon` unique | `CONFIRMED` | Không phải mọi observation là xét nghiệm |
| Procedure event | Một procedure | `hash_nguon` unique | `CONFIRMED` | Không phải mọi procedure là điều trị/phẫu thuật |
| Diagnosis concept | Một system + code + domain | Unique DDL | `CONFIRMED` | Cùng code ở các domain là các member khác nhau |
| Date | Một ngày | PK/unique DDL | `CONFIRMED` | Có technical members |

## 4. Entity Classification

| Entity | Classification |
|---|---|
| Patient, organization, provider, payer | Entity master/dimension |
| Date, geography, encounter type | Reference/conformed dimension |
| Diagnosis, medication, observation type, procedure type | Clinical concept dimension |
| Encounter | Event fact |
| Condition, medication, observation, procedure | Clinical event fact |
| Encounter context | Role dimension được dựng từ encounter fact để tránh fact-to-fact measure leakage |

## 5. Key Registry

| Cube candidate | Primary key | Null/unique evidence | Ghi chú |
|---|---|---|---|
| BasePatients | `bn_sk` | PK | Public count phải filter `bn_sk > 0` |
| BaseDates | `ngay_sk` | PK | Technical `0/-1` không phải ngày nghiệp vụ |
| BasePatientGeographies | `dia_ly_sk` | PK | Role địa lý cư trú, cùng source `dim_dia_ly` |
| BaseOrganizationGeographies | `dia_ly_sk` | PK | Role địa lý cơ sở, cùng source `dim_dia_ly` |
| BaseOrganizations | `to_chuc_sk` | PK | `to_chuc_id` unique |
| BaseProviders | `nhan_vien_sk` | PK | `nhan_vien_id` unique |
| BasePayers | `bao_hiem_sk` | PK | `bh_id` unique |
| BaseEncounterTypes | `loai_kham_sk` | PK | `ma_loai_kham` unique |
| BaseDiagnosisConcepts | `chan_doan_sk` | PK | Không join bằng `kn_id` vì không unique |
| BaseMedications | `thuoc_sk` | PK | `kn_id` unique khi khác NULL |
| BaseObservationTypes | `quan_sat_sk` | PK | `kn_id` unique khi khác NULL |
| BaseProcedureTypes | `thu_thuat_sk` | PK | `kn_id` unique khi khác NULL |
| BaseEncounters | `luot_kham_sk` | PK | `luot_kham_id` unique |
| BaseEncounterContexts | `luot_kham_sk` | PK | Cùng grain với BaseEncounters, không measures |
| BaseConditionEvents | `cd_sk` | PK | `hash_nguon` unique |
| BaseMedicationEvents | `ke_don_sk` | PK | `hash_nguon` unique |
| BaseObservationEvents | `quan_sat_event_sk` | PK | `hash_nguon` unique |
| BaseProcedureEvents | `thu_thuat_event_sk` | PK | `hash_nguon` unique |

## 6. Relationship Registry

| From | To | Join key | Cardinality | Optional | Evidence |
|---|---|---|---|---|---|
| Encounters | Patients | `bn_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| Encounters | Organizations | `to_chuc_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Encounters | Providers | `nhan_vien_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Encounters | Payers | `bao_hiem_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Encounters | EncounterTypes | `loai_kham_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| Patients | PatientGeographies | `dia_ly_cu_tru_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Patients | Dates | `ngay_sinh_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Organizations | OrganizationGeographies | `dia_ly_sk` | many-to-one | Unknown member có thể có | `CONFIRMED` |
| Providers | Organizations | `to_chuc_sk` | many-to-one | Unknown member có thể có | `CONFIRMED`, nhưng không triển khai Cube join ở phase 1 |
| ConditionEvents | Patients | `bn_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ConditionEvents | DiagnosisConcepts | `chan_doan_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ConditionEvents | EncounterContexts | `luot_kham_sk` | many-to-one | Có, giá trị `0` | `INFERRED`, quality rule kiểm tra |
| MedicationEvents | Patients | `bn_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| MedicationEvents | Medications | `thuoc_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| MedicationEvents | DiagnosisConcepts | `chan_doan_ly_do_sk` | many-to-one | Có thể unknown | `CONFIRMED` |
| MedicationEvents | Payers | `bao_hiem_sk` | many-to-one | Có thể unknown | `CONFIRMED` |
| MedicationEvents | EncounterContexts | `luot_kham_sk` | many-to-one | Có, giá trị `0` | `INFERRED`, quality rule kiểm tra |
| ObservationEvents | Patients | `bn_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ObservationEvents | ObservationTypes | `quan_sat_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ObservationEvents | EncounterContexts | `luot_kham_sk` | many-to-one | Có, khoảng 6% source không có encounter | `CONFIRMED` |
| ProcedureEvents | Patients | `bn_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ProcedureEvents | ProcedureTypes | `thu_thuat_sk` | many-to-one | No theo DDL | `CONFIRMED` |
| ProcedureEvents | DiagnosisConcepts | `chan_doan_ly_do_sk` | many-to-one | Có thể unknown | `CONFIRMED` |
| ProcedureEvents | EncounterContexts | `luot_kham_sk` | many-to-one | Có, giá trị `0` | `INFERRED`, quality rule kiểm tra |

Quy tắc graph:

1. Clinical event nối trực tiếp tới patient để không mất event không gắn encounter.
2. Clinical event chỉ nối tới `BaseEncounterContexts`, không nối tới cube sở hữu encounter measures.
3. `BaseEncounterContexts` không nối tiếp tới patient, tránh hai đường event -> patient.
4. Dùng hai role cube địa lý riêng cho patient và organization để tránh hai đường tới cùng cube.
5. Encounter dùng organization trực tiếp; không triển khai join provider -> organization ở phase 1.
6. Không định nghĩa join trực tiếp giữa hai fact clinical.

## 7. Fan-out Risk Registry

| Risk path | Mức | Metrics bị ảnh hưởng | Mitigation | Status |
|---|---|---|---|---|
| Encounter -> conditions + medications | Cao | Encounter cost, diagnosis count, medication cost | Không tạo public view multi-fact; dùng mart pair/aggregate khi cần | CLOSED_BY_DESIGN |
| Encounter -> observations + procedures | Cao | Observation/procedure counts và costs | Tách view theo metric owner | CLOSED_BY_DESIGN |
| Patient -> bất kỳ hai facts | Cao | Mọi count/sum | Không join facts qua patient | CLOSED_BY_DESIGN |
| Event -> patient trực tiếp và qua encounter | Trung bình | Count, filter nhân khẩu học | Encounter context không join patient | CLOSED_BY_DESIGN |
| Encounter -> organization trực tiếp và qua provider | Trung bình | Breakdown bệnh viện | Không triển khai provider -> organization join; provider specialty là dimension riêng | CLOSED_BY_DESIGN |
| Encounter -> patient geography và organization geography | Trung bình | Breakdown khu vực | Hai role cube địa lý có tên khác nhau | CLOSED_BY_DESIGN |
| Snapshot `*_bao_cao` từ dimension -> fact | Cao | Tổng chi phí/doanh thu bị lặp | Giữ internal, chỉ reconciliation source SQL | CLOSED_BY_DESIGN |
| Observation numeric values khác code/unit | Cao | Avg/min/max vô nghĩa | AI warning và test; bắt buộc chọn code + compatible unit | OPEN_GOVERNANCE |
| Unknown `luot_kham_sk = 0` | Cao nếu fact-to-fact | Clinical counts | Không join fact-to-fact; linked-encounter metrics loại key `0` | CLOSED_BY_DESIGN |
| Disease/procedure/medication cùng encounter | Cao | Co-occurrence attribution | Tạo aggregate/bridge upstream giai đoạn sau | OPEN_UPSTREAM |

## 8. Business Question Coverage

### Ký hiệu

- `P1`: triển khai đúng trên product giai đoạn 1.
- `P1_LIMITED`: triển khai với tên/phạm vi hẹp hơn để không làm sai nghĩa.
- `UPSTREAM`: cần fact/bridge/aggregate bổ sung trong product.
- `UNSUPPORTED`: dataset hiện không có bằng chứng cần thiết.
- `ML`: ngoài semantic metric thuần; cần feature mart và mô hình phân tích/dự báo.

### Bệnh nhân

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Tổng số bệnh nhân | `P1` | `PatientPopulation.patientCount`, loại technical members |
| Bệnh nhân mới / tái khám | `P1` | Distinct patient trên encounter có `la_luot_dau`; “mới” là lần đầu trong lịch sử đã nạp |
| Phân bố theo giới tính | `P1` | `PatientPopulation.gender` |
| Phân bố theo nhóm tuổi | `UPSTREAM` | Population age cần tuổi tại ngày chốt ổn định; event age group đã có trong từng fact |
| Phân bố theo khu vực | `P1` | Khu vực cư trú từ patient -> geography |
| Tỷ lệ bệnh nhân có bệnh nền | `UPSTREAM` | Cần patient-condition snapshot để chia cho toàn population không fan-out |
| Số bệnh trung bình / bệnh nhân | `P1_LIMITED` | Distinct patient-disease pair / patient có ít nhất một disease trong condition cohort |

### Lượt khám và nhập viện

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Tổng số lượt khám | `P1` | `EncounterAnalytics.encounterCount` |
| Số lượt khám / bệnh nhân | `P1` | Encounter count / distinct encounter patients |
| Lượt khám theo ngày / tháng / năm | `P1` | Time dimension `encounterStartAt` |
| Lượt khám theo bệnh viện | `P1` | Organization trực tiếp từ encounter |
| Lượt khám theo khoa | `UNSUPPORTED` | Provider specialty không đồng nghĩa khoa; chưa có department bridge |
| Ngoại trú vs nội trú | `P1` | Encounter type group và `isInpatient` |
| Tỷ lệ nhập viện sau khám | `UPSTREAM` | Cần xác định next encounter và cửa sổ thời gian |
| Tỷ lệ tái khám | `UPSTREAM` | Cần patient journey fact và ngưỡng 7/30 ngày rõ ràng |
| Thời gian giữa hai lần khám | `UPSTREAM` | Cần previous/next encounter timestamps |
| Thời gian nằm viện trung bình | `P1` | Average `so_ngay_nam_vien` cho inpatient |

### Bệnh và chẩn đoán

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Bệnh phổ biến nhất | `P1_LIMITED` | Chỉ condition có `la_benh_thuc_su = true` |
| Chẩn đoán phổ biến nhất | `P1` | Tất cả condition concept, gồm finding/social-history nếu có |
| Bệnh theo nhóm tuổi | `P1` | `ageGroupAtDiagnosis` |
| Bệnh theo giới tính | `P1` | Patient gender trên condition view |
| Bệnh theo khu vực | `P1` | Patient residential geography |
| Bệnh theo mùa / thời gian | `P1` | Diagnosis start time; season từ tháng bắt đầu |
| Số chẩn đoán / lượt khám | `P1_LIMITED` | Condition events có linked encounter / distinct linked encounters |
| Các bệnh thường xuất hiện cùng nhau | `UPSTREAM` | Cần patient-disease hoặc encounter-disease pair aggregate |
| Tỷ lệ mắc bệnh mãn tính | `P1_LIMITED` | Tỷ lệ trong disease-patient cohort; prevalence trên toàn population cần snapshot upstream |
| Xu hướng tăng / giảm từng bệnh | `P1` | Disease patient/event count theo time grain; growth rate là calculated/multi-stage sau |

### Điều trị

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Phương pháp điều trị phổ biến | `UPSTREAM` | Procedure source chưa phân loại treatment; chỉ công bố “procedure phổ biến” |
| Số lần điều trị / bệnh nhân | `P1_LIMITED` | Procedure events / procedure patients, không gọi là toàn bộ điều trị |
| Điều trị theo loại bệnh | `P1_LIMITED` | Chỉ procedure reason; không suy diễn mọi condition cùng encounter là nguyên nhân |
| Thời gian điều trị trung bình | `P1_LIMITED` | Procedure duration, không phải episode điều trị |
| Tỷ lệ điều trị thành công | `UNSUPPORTED` | Không có clinical outcome chuẩn |
| Tỷ lệ tái nhập viện | `UPSTREAM` | Cần readmission fact |
| Tỷ lệ biến chứng | `UNSUPPORTED` | Không có complication/outcome attribution |
| Điều trị nội trú vs ngoại trú | `P1_LIMITED` | Procedure event theo encounter context |

### Thuốc

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Thuốc được kê nhiều nhất | `P1` | Medication event count theo RxNorm concept |
| Số thuốc trung bình / đơn | `UNSUPPORTED` | Không có prescription header |
| Thuốc theo loại bệnh | `P1_LIMITED` | Theo reason concept; đồng hiện với condition cần bridge upstream |
| Thuốc theo nhóm tuổi | `P1` | `ageGroupAtPrescription` |
| Các thuốc thường được kê cùng nhau | `UPSTREAM` | Cần co-prescription pair aggregate và quy tắc cửa sổ |
| Tần suất sử dụng thuốc | `P1` | Event count, dispenses và events/patient |
| Thời gian sử dụng thuốc | `P1` | Average/sum duration, ghi rõ event grain |

### Xét nghiệm và thủ thuật

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Xét nghiệm phổ biến nhất | `P1` | Observation category `laboratory` theo LOINC |
| Số xét nghiệm / lượt khám | `P1_LIMITED` | Lab observations có linked encounter / linked encounters |
| Xét nghiệm theo bệnh | `UPSTREAM` | Cần attribution bridge; cùng encounter không đủ chứng minh |
| Tỷ lệ kết quả bất thường | `UNSUPPORTED` | `la_bat_thuong` chưa có reference range |
| Thủ thuật phổ biến | `P1` | Procedure event count theo concept |
| Số thủ thuật / bệnh nhân | `P1` | Procedure event count / distinct procedure patients |
| Chi phí xét nghiệm / thủ thuật | `P1_LIMITED` | Procedure cost có; observation/lab cost không có |

### Chi phí

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Tổng chi phí y tế | `UNSUPPORTED` | Không cộng encounter, medication và procedure costs vì có thể chồng lặp |
| Chi phí trung bình / bệnh nhân | `P1_LIMITED` | Encounter claim cost / distinct encounter patients |
| Chi phí trung bình / lượt khám | `P1` | Average encounter claim cost |
| Chi phí theo bệnh | `UPSTREAM` | Cần billing transaction-diagnosis allocation |
| Chi phí theo bệnh viện | `P1` | Encounter cost theo organization |
| Chi phí theo khoa | `UNSUPPORTED` | Chưa có department grain/bridge |
| Chi phí thuốc | `P1` | Medication fact |
| Chi phí xét nghiệm | `UNSUPPORTED` | Observation không có cost |
| Chi phí nội trú | `P1` | Encounter cost filter inpatient |
| Nhóm bệnh có chi phí cao nhất | `UPSTREAM` | Cần cost allocation theo diagnosis group |

### Hiệu suất bệnh viện

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Số bệnh nhân / bệnh viện | `P1` | Distinct encounter patients theo organization |
| Số lượt khám / bệnh viện | `P1` | Encounter count theo organization |
| Số lượt khám / khoa | `UNSUPPORTED` | Chưa có department |
| Công suất sử dụng giường bệnh | `UNSUPPORTED` | Không có bed capacity/bed-day denominator |
| Thời gian nằm viện trung bình | `P1` | Inpatient length of stay theo organization |
| Tỷ lệ tái nhập viện | `UPSTREAM` | Cần readmission fact |
| Tỷ lệ chuyển viện | `UNSUPPORTED` | Không có transfer disposition |
| Tỷ lệ tử vong | `UNSUPPORTED` | Death date không đủ quy thuộc tử vong cho bệnh viện |
| Chi phí trung bình / bệnh viện | `P1` | Average encounter claim cost theo organization |

### Phân tích nâng cao

| Nhu cầu | Trạng thái | Thiết kế semantic |
|---|---|---|
| Phân nhóm bệnh nhân | `ML` | Semantic views cung cấp feature; clustering nằm ngoài Cube metric |
| Phân nhóm bệnh theo đặc điểm bệnh nhân | `P1_LIMITED` | Descriptive slicing được; clustering cần feature mart/ML |
| Phát hiện bệnh đồng mắc | `UPSTREAM` | Cần co-morbidity aggregate |
| Dự đoán nguy cơ tái nhập viện | `ML` | Cần readmission label và feature mart |
| Dự đoán thời gian nằm viện | `ML` | Cần feature mart/model; LOS hiện là target lịch sử |
| Dự đoán chi phí điều trị | `ML` | Cần định nghĩa episode/cost target |
| Phát hiện bệnh nhân nguy cơ cao | `ML` | Cần risk definition/label |
| Phân tích hành trình bệnh nhân | `UPSTREAM` | Cần patient journey/next-event fact |
| Phân tích progression của bệnh | `UPSTREAM` | Cần disease episode/state model |
| Phân tích yếu tố ảnh hưởng kết quả điều trị | `ML/UNSUPPORTED` | Hiện chưa có outcome đáng tin cậy |

## 9. Metric Catalog Giai đoạn 1

### Population và encounter

| Measure | Business definition | Owner | Aggregation | Additivity | Default time |
|---|---|---|---|---|---|
| `patientCount` | Số bệnh nhân thật trong dimension, loại `bn_sk <= 0` | Patients | count | Non-additive khi cộng các nhóm overlap | Không có |
| `deceasedPatientCount` | Bệnh nhân có ghi nhận tử vong | Patients | filtered count | Non-additive | Không có |
| `encounterCount` | Tổng encounter trong filter context | Encounters | count/sum row flag | Additive | Encounter start |
| `uniqueEncounterPatients` | Distinct bệnh nhân có encounter | Encounters | count distinct `bn_sk` | Non-additive | Encounter start |
| `encountersPerPatient` | `encounterCount / uniqueEncounterPatients` | Encounters | ratio | Non-additive | Encounter start |
| `newPatientCount` | Distinct patient có encounter được đánh dấu lần đầu trong lịch sử đã nạp | Encounters | filtered count distinct | Non-additive | Encounter start |
| `returningPatientCount` | Distinct patient có encounter không phải lượt đầu | Encounters | filtered count distinct | Non-additive | Encounter start |
| `inpatientEncounterCount` | Encounter có loại nội trú | Encounters | filtered count | Additive | Encounter start |
| `outpatientEncounterCount` | Encounter thuộc nhóm ngoại trú | Encounters | filtered count | Additive | Encounter start |
| `averageEncounterDurationMinutes` | Trung bình phút giữa start và end hợp lệ | Encounters | avg | Non-additive | Encounter start |
| `averageLengthOfStayDays` | Trung bình số ngày nằm viện của inpatient encounter | Encounters | filtered avg | Non-additive | Encounter start |

### Encounter cost

| Measure | Business definition | Owner | Aggregation | Additivity | Warning |
|---|---|---|---|---|---|
| `totalEncounterBaseCost` | Tổng chi phí cơ bản encounter | Encounters | sum | Additive | Không cộng với các domain costs để tạo tổng y tế |
| `totalEncounterClaimCost` | Tổng claim cost ghi trên encounter | Encounters | sum | Additive | Coverage zero vẫn là giá trị nguồn |
| `totalEncounterPayerCoverage` | Tổng payer coverage trên encounter | Encounters | sum | Additive | Không dùng payer snapshot |
| `totalEncounterOutOfPocket` | Tổng `claim cost - payer coverage` | Encounters | sum | Additive | Giá trị âm là quality exception, không tự sửa |
| `averageEncounterClaimCost` | Trung bình claim cost trên encounter có giá trị | Encounters | avg | Non-additive | Zero được giữ, NULL bị loại bởi AVG |
| `encounterCoverageRate` | `SUM(payer coverage) / SUM(claim cost) * 100` | Encounters | ratio | Non-additive | Trả NULL khi denominator bằng 0 |
| `encounterClaimCostPerPatient` | Claim cost / distinct encounter patients | Encounters | ratio | Non-additive | Không phải tổng chi phí y tế trên bệnh nhân |

### Condition

| Measure | Business definition | Owner | Aggregation | Additivity | Warning |
|---|---|---|---|---|---|
| `diagnosisEventCount` | Tổng condition event, gồm disease/finding/social history | ConditionEvents | count | Additive | Không gọi là số bệnh |
| `uniqueDiagnosedPatients` | Distinct bệnh nhân có condition event | ConditionEvents | count distinct | Non-additive | Không bằng toàn population |
| `diseaseEventCount` | Condition event có `la_benh_thuc_su` | ConditionEvents | filtered count | Additive | Phụ thuộc upstream classification |
| `uniqueDiseasePatients` | Distinct patient có ít nhất một disease event | ConditionEvents | filtered count distinct | Non-additive | Không bằng prevalence toàn population |
| `activeDiseaseEventCount` | Disease còn active tại ngày chốt của fact | ConditionEvents | filtered count | Additive tại một cutoff | Không cộng qua nhiều cutoff |
| `chronicDiseaseEventCount` | Disease được đánh dấu mãn tính | ConditionEvents | filtered count | Additive tại một cutoff | Catalog chronic hiện chưa enrichment đầy đủ |
| `uniqueChronicDiseasePatients` | Distinct patient có chronic disease event | ConditionEvents | filtered count distinct | Non-additive | Không phải tỷ lệ bệnh nền toàn population |
| `distinctPatientDiseasePairs` | Số cặp patient + disease concept duy nhất | ConditionEvents | count distinct composite | Non-additive | Loại technical keys |
| `averageDiseasesPerDiseasePatient` | Patient-disease pairs / disease patients | ConditionEvents | ratio | Non-additive | Chỉ denominator patient có disease |
| `diagnosesPerLinkedEncounter` | Condition events có encounter / distinct linked encounters | ConditionEvents | ratio | Non-additive | Loại `luot_kham_sk = 0` |
| `averageDiseaseDurationDays` | Trung bình duration của disease tại cutoff | ConditionEvents | filtered avg | Non-additive | Cutoff-dependent |

### Medication

| Measure | Business definition | Owner | Aggregation | Additivity | Warning |
|---|---|---|---|---|---|
| `medicationEventCount` | Số dòng thuốc được kê | MedicationEvents | count | Additive | Không gọi là số đơn thuốc |
| `uniqueMedicationPatients` | Distinct patient có medication event | MedicationEvents | count distinct | Non-additive | Không cộng theo tháng |
| `medicationEventsPerPatient` | Medication events / medication patients | MedicationEvents | ratio | Non-additive | Event grain |
| `totalDispenses` | Tổng số lần cấp ghi nhận | MedicationEvents | sum | Additive | Không phải adherence |
| `averageMedicationDurationDays` | Trung bình thời gian sử dụng của event có end hợp lệ | MedicationEvents | avg | Non-additive | Active event có thể chưa có duration đầy đủ |
| `activeMedicationEventCount` | Medication event đang sử dụng tại cutoff | MedicationEvents | filtered count | Additive tại một cutoff | Không cộng qua cutoff |
| `totalMedicationCost` | Tổng medication total cost | MedicationEvents | sum | Additive trong fact | Không cộng với encounter claim cost |
| `averageMedicationCost` | Trung bình total cost mỗi medication event | MedicationEvents | avg | Non-additive | Không phải cost per prescription header |
| `totalMedicationPayerCoverage` | Tổng payer coverage của medication events | MedicationEvents | sum | Additive | Coverage zero giữ nguyên |

### Observation

| Measure | Business definition | Owner | Aggregation | Additivity | Warning |
|---|---|---|---|---|---|
| `observationCount` | Tổng observation mọi category | ObservationEvents | count | Additive | Không gọi toàn bộ là xét nghiệm |
| `laboratoryObservationCount` | Observation category `laboratory` | ObservationEvents | filtered count | Additive | Một lab result event, không phải lab order |
| `uniqueObservedPatients` | Distinct patient có observation | ObservationEvents | count distinct | Non-additive | Không cộng theo period |
| `observationsPerLinkedEncounter` | Linked observations / distinct linked encounters | ObservationEvents | ratio | Non-additive | Loại observation không có encounter |
| `laboratoryObservationsPerLinkedEncounter` | Linked laboratory observations / linked encounters | ObservationEvents | ratio | Non-additive | Denominator chỉ encounter có linked lab |
| `averageNumericValue` | Trung bình `gia_tri_so` | ObservationEvents | avg | Non-additive | Chỉ dùng khi cùng code, unit và compatible type |
| `minimumNumericValue` | Giá trị số nhỏ nhất | ObservationEvents | min | Non-additive | Cùng điều kiện code/unit |
| `maximumNumericValue` | Giá trị số lớn nhất | ObservationEvents | max | Non-additive | Cùng điều kiện code/unit |

Không tạo `abnormalRate` ở giai đoạn 1 vì numerator hiện không được xác định.

### Procedure

| Measure | Business definition | Owner | Aggregation | Additivity | Warning |
|---|---|---|---|---|---|
| `procedureEventCount` | Tổng procedure event | ProcedureEvents | count | Additive | Không gọi mặc định là phẫu thuật/điều trị |
| `uniqueProcedurePatients` | Distinct patient có procedure | ProcedureEvents | count distinct | Non-additive | Không cộng theo period |
| `proceduresPerPatient` | Procedure events / procedure patients | ProcedureEvents | ratio | Non-additive | Event grain |
| `proceduresPerLinkedEncounter` | Linked procedures / distinct linked encounters | ProcedureEvents | ratio | Non-additive | Loại encounter key `0` |
| `averageProcedureDurationMinutes` | Trung bình thời gian procedure hợp lệ | ProcedureEvents | avg | Non-additive | Không phải treatment episode duration |
| `totalProcedureCost` | Tổng base cost procedure | ProcedureEvents | sum | Additive trong fact | Không cộng với encounter claim cost |
| `averageProcedureCost` | Trung bình base cost mỗi procedure event | ProcedureEvents | avg | Non-additive | Event grain |

## 10. Dimension Catalog

| Domain | Dimensions công bố | Dimensions internal/ẩn |
|---|---|---|
| Patient | gender, raceSource, ethnicity, maritalStatus, residentialState, residentialCounty, residentialCity | patientId, patientName, address, exact coordinates |
| Encounter | encounterClass, encounterTypeName, inpatientOutpatientGroup, isInpatient, isEmergency, ageAtEncounter, ageGroupAtEncounter, encounterStartAt, encounterEndAt | encounterKey, patientKey, dimension SKs |
| Organization | organizationName, organizationState, organizationCity, facilityType khi có dữ liệu | organizationId, phone, exact address, snapshot revenue |
| Provider | providerGender, sourceSpecialty | providerId, providerName mặc định ẩn, provider snapshot utilization |
| Diagnosis | diagnosisCode, diagnosisName, codeSystem, conceptDomain, semanticClass, normalizedDiseaseGroup khi có | concept IDs, confidence internals theo nhu cầu |
| Medication | medicationCode, medicationName, codeSystem, activeIngredient/drugGroup khi được enrichment | concept IDs |
| Observation | observationCode, observationName, codeSystem, category, valueType, unit, textValue, measuredAt, ageGroupAtMeasurement | raw hash/audit IDs |
| Procedure | procedureCode, procedureName, codeSystem, procedureGroup/class khi được enrichment, procedureStartAt, ageGroupAtEvent | raw hash/audit IDs |
| Payer | payerName, payerType, headquartersState | payer snapshots |

### Time semantics

| Entity | Default time | Các time khác | AI guidance |
|---|---|---|---|
| Encounter | `encounterStartAt` | `encounterEndAt` | Dùng start cho volume/trend; end cho discharge/LOS context |
| Condition | `conditionStartDate` | `conditionEndDate`, `dataCutoffDate` | Các date được suy ra từ date SK dương; active/chronic và duration phụ thuộc cutoff |
| Medication | `medicationStartAt` | `medicationEndAt`, cutoff date | Start cho kê thuốc; end cho kết thúc sử dụng |
| Observation | `measuredAt` | Không có | Đây là thời điểm đo/ghi nhận kết quả |
| Procedure | `procedureStartAt` | `procedureEndAt` | Start cho volume; duration dùng cả start/end |

## 11. Semantic IR

```yaml
semantic_model:
  scope: product_phase_1
  status: READY_WITH_ASSUMPTIONS
  domains:
    - patient_population
    - encounter_activity
    - disease
    - medication
    - observation
    - procedure
    - encounter_cost
    - hospital_performance

  entities:
    patient:
      source: product.dim_benh_nhan
      classification: dimension
      grain: one_row_per_patient
      primary_key: bn_sk
      evidence: CONFIRMED
    encounter:
      source: product.fact_luot_kham
      classification: event_fact
      grain: one_row_per_encounter
      primary_key: luot_kham_sk
      evidence: CONFIRMED
    condition_event:
      source: product.fact_chan_doan
      classification: clinical_event_fact
      grain: one_row_per_condition_event
      primary_key: cd_sk
      evidence: CONFIRMED
    medication_event:
      source: product.fact_ke_don_thuoc
      classification: clinical_event_fact
      grain: one_row_per_prescribed_medication_line
      primary_key: ke_don_sk
      evidence: CONFIRMED
    observation_event:
      source: product.fact_quan_sat
      classification: clinical_event_fact
      grain: one_row_per_observation
      primary_key: quan_sat_event_sk
      evidence: CONFIRMED
    procedure_event:
      source: product.fact_thu_thuat
      classification: clinical_event_fact
      grain: one_row_per_procedure
      primary_key: thu_thuat_event_sk
      evidence: CONFIRMED

  relationship_policy:
    fact_to_fact_joins: forbidden
    clinical_event_to_encounter: via_dimension_only_encounter_context
    clinical_event_to_patient: direct_many_to_one
    organization_path_for_encounters: direct_only

  metric_ownership:
    patient_population: patient
    encounter_volume_and_cost: encounter
    diagnosis_and_disease: condition_event
    medication_use_and_cost: medication_event
    observation_and_lab: observation_event
    procedure_and_procedure_cost: procedure_event

  assumptions:
    - quality_checks_are_required_before_release
    - first_encounter_means_first_in_loaded_history
    - disease_metrics_trust_upstream_la_benh_thuc_su
    - chronic_metrics_use_product_cutoff_logic
    - zero_coverage_is_not_missing

  blocked_capabilities:
    - readmission_and_patient_journey
    - disease_cost_allocation
    - co_morbidity_and_co_prescription
    - abnormal_observation_rate
    - treatment_outcomes
    - department_and_bed_capacity_analytics
```

## 12. Semantic Graph

```text
BasePatientGeographies <--- BasePatients <--- BaseEncounters ---> BaseOrganizations ---> BaseOrganizationGeographies
                              ^                    |
                              |                    +--> BaseProviders
                              |                    +--> BasePayers
                         |                    +--> BaseEncounterTypes
                         |
                         +--- BaseConditionEvents ---> BaseDiagnosisConcepts
                         |            |
                         |            +--> BaseEncounterContexts --> organization/provider/type dimensions
                         |
                         +--- BaseMedicationEvents --> BaseMedications
                         |            |              BasePayers
                         |            |              BaseDiagnosisConcepts (reason role)
                         |            +--> BaseEncounterContexts
                         |
                         +--- BaseObservationEvents --> BaseObservationTypes
                         |            +--> BaseEncounterContexts
                         |
                         +--- BaseProcedureEvents --> BaseProcedureTypes
                                      |              BaseDiagnosisConcepts (reason role)
                                      +--> BaseEncounterContexts
```

`BaseEncounterContexts` đọc cùng bảng với `BaseEncounters` nhưng không có measures và không nối patient. Đây là boundary chủ ý để clinical views dùng loại khám/bệnh viện mà không kéo encounter measures vào grain clinical event.

## 13. Cube Design Records

| Cube | Source | Public | Measures | Join chính |
|---|---|---:|---|---|
| BaseDates | `product.dim_ngay` | false | Không | Không |
| BasePatientGeographies | `product.dim_dia_ly` | false | Không | Không |
| BaseOrganizationGeographies | `product.dim_dia_ly` | false | Không | Không |
| BaseOrganizations | `product.dim_to_chuc` | false | Không public | Organization geography role |
| BaseProviders | `product.dim_nhan_vien` | false | Không public | Không; organization đi trực tiếp từ encounter |
| BasePayers | `product.dim_bao_hiem` | false | Không public | Không |
| BaseEncounterTypes | `product.dim_loai_kham` | false | Không | Không |
| BaseDiagnosisConcepts | `product.dim_chan_doan` | false | Không | Không |
| BaseMedications | `product.dim_thuoc` | false | Không | Không |
| BaseObservationTypes | `product.dim_quan_sat` | false | Không | Không |
| BaseProcedureTypes | `product.dim_thu_thuat` | false | Không | Không |
| BasePatients | `product.dim_benh_nhan` | false | Population measures | Birth date, geography |
| BaseEncounters | `product.fact_luot_kham` | false | Encounter, patient reach, LOS, cost | Patient, organization, provider, payer, type |
| BaseEncounterContexts | `product.fact_luot_kham` | false | Không | Organization, provider, type; không patient/payer |
| BaseConditionEvents | `product.fact_chan_doan` | false | Diagnosis/disease measures | Patient, diagnosis, encounter context |
| BaseMedicationEvents | `product.fact_ke_don_thuoc` | false | Medication measures/cost | Patient, medication, payer, reason, encounter context |
| BaseObservationEvents | `product.fact_quan_sat` | false | Observation/lab/value measures | Patient, observation type, encounter context |
| BaseProcedureEvents | `product.fact_thu_thuat` | false | Procedure measures/cost | Patient, procedure type, reason, encounter context |

## 14. View Design Records

| View | Base grain | Mục đích | Measures | Join paths cho phép |
|---|---|---|---|---|
| PatientPopulation | Patient | Population và nhân khẩu học | Patient count, deceased count | Patient -> geography, patient -> birth date |
| EncounterAnalytics | Encounter | Volume, patient reach, type, time, duration | Encounter measures, không lấy patient measures | Encounter -> patient/geography; organization; provider; payer; type |
| DiseaseAnalytics | Condition event | Diagnosis, disease, chronic và trend | Condition-owned measures | Condition -> patient/geography; diagnosis; encounter context dimensions |
| MedicationAnalytics | Medication event | Kê/cấp thuốc, duration, cost | Medication-owned measures | Medication event -> patient, medication, payer, reason, encounter context |
| ObservationAnalytics | Observation event | Observation, lab, vital và giá trị | Observation-owned measures | Observation -> patient, type, encounter context |
| ProcedureAnalytics | Procedure event | Procedure volume, duration và cost | Procedure-owned measures | Procedure -> patient, type, reason, encounter context |
| HospitalPerformance | Encounter | Utilization và encounter performance theo tổ chức | Encounter-owned volume, patient, LOS, cost | Encounter -> organization/type; patient chỉ để breakdown |
| EncounterCostAnalytics | Encounter | Chi phí encounter, payer coverage, out-of-pocket | Encounter cost measures | Encounter -> organization, payer, type, patient demographics |

Không tạo một universal view chứa nhiều fact.

## 15. AI Context Plan

| Public surface | AI instruction bắt buộc |
|---|---|
| PatientPopulation | “Số bệnh nhân” dùng `patientCount`; không dùng encounter patient count nếu câu hỏi nói toàn population |
| EncounterAnalytics | “Số bệnh nhân được khám” dùng `uniqueEncounterPatients`; “số lượt khám” dùng `encounterCount` |
| EncounterAnalytics | “Bệnh nhân mới” là lần đầu trong toàn bộ lịch sử đã nạp, không phải người đăng ký mới |
| DiseaseAnalytics | “Bệnh” dùng disease-filtered measures; “chẩn đoán/condition” dùng all-condition measures |
| DiseaseAnalytics | Chronic/active phụ thuộc ngày chốt của product; không diễn giải là trạng thái ngoài dataset |
| MedicationAnalytics | Dùng “lần kê thuốc/dòng thuốc được kê”, không gọi `medicationEventCount` là số đơn thuốc |
| MedicationAnalytics | Reason diagnosis là lý do ghi trên medication row, không chứng minh quan hệ với mọi condition cùng encounter |
| ObservationAnalytics | “Xét nghiệm” dùng laboratory-filtered measures; không dùng tổng observations |
| ObservationAnalytics | Numeric avg/min/max chỉ hợp lệ khi cùng code, unit và value type |
| ProcedureAnalytics | Procedure không mặc định là phẫu thuật hoặc phương pháp điều trị |
| EncounterCostAnalytics | Không cộng encounter cost với medication/procedure cost để tạo “tổng chi phí y tế” |
| HospitalPerformance | Organization là cơ sở gắn trực tiếp với encounter; provider specialty không phải khoa |

## 16. Security Matrix

Dữ liệu Synthea là synthetic, nhưng semantic contract vẫn tránh công bố identifier và trường giống PII nếu không cần cho câu hỏi phân tích.

| Member | Sensitivity | Public view | Rule |
|---|---|---|---|
| Patient UUID/SK | Internal identifier | Không | `public: false` |
| Họ, tên, địa chỉ bệnh nhân | PII-like synthetic | Không | Không include vào public views |
| Exact latitude/longitude | Sensitive/high cardinality | Không mặc định | Chỉ expose nếu có use case bản đồ được duyệt |
| Provider UUID/name | PII-like synthetic | Không mặc định | Public specialty và gender; tên cần phê duyệt riêng |
| Organization name/location | Business dimension | Có | Public |
| Clinical codes/descriptions | Clinical | Có | Public |
| Cost measures | Business sensitive | Có trong môi trường hiện tại | Chưa có role restriction vì yêu cầu authorization chưa được cung cấp |

Không thiết kế row-level access policy ở giai đoạn này vì chưa có tenant/organization authorization requirement. Trạng thái: `NOT_SPECIFIED`.

## 17. Performance và Pre-aggregation Candidates

Semantic correctness được ưu tiên trước. Với quy mô hiện tại, pre-aggregation chỉ ở trạng thái đề xuất:

| Candidate | Grain | Measures | Dimensions | Status |
|---|---|---|---|---|
| EncounterMonthly | Tháng + organization + encounter type | encounter count, unique patients, encounter costs | organization, type | `PROPOSED_AFTER_WORKLOAD` |
| DiseaseMonthly | Tháng + diagnosis concept + age group + gender | disease events, unique disease patients | diagnosis, age group, gender | `PROPOSED_AFTER_WORKLOAD` |
| MedicationMonthly | Tháng + medication + age group | medication events, patients, total cost | medication, age group | `PROPOSED_AFTER_WORKLOAD` |
| ObservationDaily | Ngày + observation code + unit + category | count, avg/min/max numeric value | code, unit, category | `PROPOSED_AFTER_WORKLOAD` |

Không triển khai pre-aggregation cho distinct patient metrics trước khi test tính tương thích qua nhiều time periods.

## 18. Risks và Assumptions

| ID | Nội dung | Evidence | Ảnh hưởng | Xử lý |
|---|---|---|---|---|
| R001 | Quality checks chưa được chạy/xác nhận | `UNKNOWN` | Toàn bộ model | Bắt buộc chạy trước release |
| R002 | Cube image chưa khóa phiên bản | `CONFIRMED` | Cú pháp YAML/views | Pin version và đối chiếu official docs trước code |
| R003 | Disease classification chưa được kiểm chứng runtime | `UNKNOWN` | Disease/chronic metrics | Reconcile sample và distribution của `la_benh_thuc_su` |
| R004 | Chronic catalog enrichment hiện chưa đầy đủ | `CONFIRMED` | Chronic metrics chủ yếu dựa duration | Mô tả provenance; không gọi là clinical registry chuẩn |
| R005 | Population age tại cutoff chưa materialize | `CONFIRMED` | Age distribution toàn population | Thêm upstream snapshot/column ở phase sau |
| R006 | Clinical events có encounter key `0` | `CONFIRMED` về rule | Per-encounter ratios | Tách linked numerator/denominator và ghi rõ scope |
| R007 | Observation values có nhiều unit/type | `CONFIRMED` | Numeric aggregations | Filter/group code + unit + type; thêm tests |
| R008 | Costs giữa các facts có thể overlap | `CONFIRMED` | Total medical cost | Không tạo combined total |
| R009 | Provider organization và encounter organization có hai path | `INFERRED` | Hospital breakdown | Chỉ dùng direct encounter organization |
| R010 | “Khoa” không tồn tại ở product phase 1 | `CONFIRMED` | Department KPIs | Không dùng specialty làm alias |

## 19. Semantic Readiness Gate

| Check | Kết quả |
|---|---|
| Fact-like cube có grain rõ | PASS |
| Cube có primary key | PASS theo DDL; runtime validation pending |
| Relationship có cardinality | PASS |
| Fan-out paths đã phân tích | PASS |
| Metric ownership rõ | PASS |
| Distinct metrics nêu entity được distinct | PASS |
| Ratio có numerator/denominator | PASS |
| Time dimension có business meaning | PASS |
| View theo use case và deterministic path | PASS |
| Public descriptions/AI context đã lập kế hoạch | PASS |
| Security-sensitive members đã nhận diện | PASS |
| Optimization không che semantic problem | PASS |
| Toàn bộ KPI người dùng đều có dữ liệu | FAIL, đã scope/đánh dấu rõ |
| Cube version/syntax đã khóa | PENDING |
| Product quality gate đã chạy và pass | PENDING |

Kết luận: `READY_WITH_ASSUMPTIONS` cho các metric `P1` và `P1_LIMITED`. Các metric `UPSTREAM`, `UNSUPPORTED` và `ML` không thuộc code generation giai đoạn 1.
