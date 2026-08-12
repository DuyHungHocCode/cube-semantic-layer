# Hướng Dẫn Sử Dụng Cube Core

Tài liệu này dành cho người dùng phân tích dữ liệu, data analyst, data engineer và người kiểm thử semantic layer của dự án `synthea-cube-analytics`.

## 1. Cube Core Là Gì?

Cube Core là semantic layer nằm giữa database và người dùng phân tích.

Trong dự án này:

```text
PostgreSQL product schema
        -> Cube Core semantic layer
        -> Cube Playground / REST API / GraphQL / SQL API
        -> người dùng, BI tool, AI agent
```

Cube Core giúp biến bảng vật lý như `product.fact_luot_kham`, `product.fact_chan_doan` thành các đối tượng phân tích dễ hiểu hơn như:

- `EncounterAnalytics.encounterCount`: Tổng số lượt khám.
- `PatientPopulation.patientCount`: Tổng số bệnh nhân.
- `DiseaseAnalytics.uniqueDiseasePatients`: Số bệnh nhân có bệnh.
- `MedicationAnalytics.totalMedicationCost`: Tổng chi phí thuốc.

Người dùng không cần biết toàn bộ join SQL hoặc grain của từng bảng. Cube đã đóng gói logic đó thành metric và dimension có định nghĩa rõ ràng.

## 2. Các Khái Niệm Chính

### 2.1 Cube

Cube là mô hình semantic cho một entity hoặc fact table.

Ví dụ nội bộ của dự án:

| Cube | Source table | Grain |
|---|---|---|
| `BasePatients` | `product.dim_benh_nhan` | Một dòng cho một bệnh nhân |
| `BaseEncounters` | `product.fact_luot_kham` | Một dòng cho một lượt khám |
| `BaseConditionEvents` | `product.fact_chan_doan` | Một dòng cho một condition event |
| `BaseMedicationEvents` | `product.fact_ke_don_thuoc` | Một dòng cho một lần kê thuốc |

Trong dự án này, các cube bắt đầu bằng `Base*` là internal cube. Người dùng không query trực tiếp các cube này.

### 2.2 Public View

Public view là lớp giao diện phân tích được publish cho người dùng.

View không phải database view trong PostgreSQL. Đây là một đối tượng của Cube dùng để:

- Chọn sẵn metric và dimension an toàn.
- Ẩn khóa kỹ thuật như UUID, surrogate key, hash.
- Tránh query sai grain hoặc fan-out.
- Đặt tên field thân thiện với nghiệp vụ.
- Hướng dẫn AI/user chọn metric đúng.

Ví dụ:

`DiseaseAnalytics` là public view cho phân tích bệnh. Nó expose các metric như:

- `diagnosisEventCount`: Tổng số chẩn đoán.
- `diseaseEventCount`: Tổng số sự kiện bệnh.
- `uniqueDiseasePatients`: Số bệnh nhân có bệnh.

Nó không expose trực tiếp `BaseEncounters.encounterCount`, vì nếu trộn fact chẩn đoán với fact lượt khám có thể làm sai số liệu.

### 2.3 Measure

Measure là chỉ tiêu được tính toán bằng aggregation.

Ví dụ:

| Measure | Ý nghĩa |
|---|---|
| `patientCount` | Đếm số bệnh nhân |
| `encounterCount` | Đếm số lượt khám |
| `totalEncounterClaimCost` | Tổng chi phí claim của lượt khám |
| `encounterCoverageRate` | Tỷ lệ bảo hiểm chi trả |

Measure thường là count, sum, average, min, max, ratio hoặc count distinct.

### 2.4 Dimension

Dimension là trường dùng để lọc, nhóm hoặc chia nhỏ measure.

Ví dụ:

| Dimension | Dùng để phân tích |
|---|---|
| `patientGender` | Theo giới tính bệnh nhân |
| `ageGroupAtEncounter` | Theo nhóm tuổi tại lượt khám |
| `organizationName` | Theo bệnh viện/cơ sở |
| `encounterClass` | Theo loại khám |
| `diagnosisName` | Theo tên bệnh/chẩn đoán |

Ví dụ câu hỏi:

```text
Số lượt khám theo bệnh viện?
```

Trong Cube:

- Measure: `EncounterAnalytics.encounterCount`
- Dimension: `EncounterAnalytics.organizationName`

### 2.5 Time Dimension

Time dimension là dimension thời gian, dùng để phân tích theo ngày, tháng, quý, năm.

Ví dụ:

| View | Time dimension mặc định |
|---|---|
| `EncounterAnalytics` | `encounterStartAt` |
| `DiseaseAnalytics` | `conditionStartDate` |
| `MedicationAnalytics` | `medicationStartAt` |
| `ObservationAnalytics` | `measuredAt` |
| `ProcedureAnalytics` | `procedureStartAt` |

### 2.6 Segment

Segment là bộ lọc đặt tên sẵn.

Ví dụ:

- `EncounterAnalytics.inpatientEncounters`: Chỉ lượt nội trú.
- `EncounterAnalytics.outpatientEncounters`: Chỉ lượt ngoại trú.
- `DiseaseAnalytics.chronicDiseases`: Chỉ bệnh mãn tính.
- `ObservationAnalytics.laboratoryObservations`: Chỉ observation thuộc nhóm xét nghiệm.

Segment giúp người dùng không phải tự nhớ điều kiện SQL.

## 3. Vì Sao Không Query Trực Tiếp Base Cube?

Base cube là lớp kỹ thuật dùng để build public views. Nếu query trực tiếp nhiều base cube, người dùng có thể vô tình tạo query sai.

Ví dụ query sai:

```text
BaseConditionEvents.ageGroupAtDiagnosis
BasePatients.deceasedRate
BaseEncounters.newPatientCount
```

Query này trộn:

- Fact chẩn đoán.
- Dimension bệnh nhân.
- Fact lượt khám.

Cube không có join path an toàn cho ba grain này cùng lúc. Nếu ép join, số liệu có thể bị nhân dòng.

Base cubes được đánh dấu `public: false`; người dùng dùng public views để có field set và join path đã curate. Demo không triển khai permission hoặc `queryRewrite`.

## 4. Danh Sách Public Views

### 4.1 `PatientPopulation`

Dùng cho population và nhân khẩu học.

Use cases:

- Tổng số bệnh nhân.
- Phân bố bệnh nhân theo giới tính.
- Phân bố bệnh nhân theo khu vực cư trú.
- Tỷ lệ bệnh nhân có ghi nhận tử vong.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `patientCount` | Tổng số bệnh nhân |
| `deceasedPatientCount` | Số bệnh nhân có ghi nhận tử vong |
| `deceasedRate` | Tỷ lệ bệnh nhân có ghi nhận tử vong |

`deceasedRate` trả ratio `0..1` và được Cube format thành phần trăm.

Dimension thường dùng:

| Dimension | Ý nghĩa |
|---|---|
| `gender` | Giới tính |
| `raceSource` | Chủng tộc nguồn |
| `ethnicity` | Dân tộc |
| `residentialState` | Bang cư trú |
| `residentialCity` | Thành phố cư trú |

Ví dụ:

```text
Có bao nhiêu bệnh nhân theo giới tính?
```

Chọn:

- Measure: `PatientPopulation.patientCount`
- Dimension: `PatientPopulation.gender`

### 4.2 `EncounterAnalytics`

Dùng cho lượt khám, bệnh nhân được khám, loại khám, thời gian và LOS.

Use cases:

- Tổng số lượt khám.
- Số lượt khám theo ngày/tháng/năm.
- Lượt khám theo bệnh viện.
- Nội trú vs ngoại trú.
- Bệnh nhân mới/tái khám theo lịch sử đã nạp.
- Thời gian nằm viện trung bình.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `encounterCount` | Tổng số lượt khám |
| `uniqueEncounterPatients` | Số bệnh nhân được khám |
| `encountersPerPatient` | Số lượt khám trung bình trên bệnh nhân |
| `newPatientCount` | Bệnh nhân có lượt khám đầu tiên trong lịch sử đã nạp |
| `returningPatientCount` | Bệnh nhân có lượt khám không phải lượt đầu |
| `inpatientEncounterCount` | Số lượt nội trú |
| `outpatientEncounterCount` | Số lượt ngoại trú |
| `averageLengthOfStayDays` | Thời gian nằm viện trung bình |

Dimension thường dùng:

| Dimension | Ý nghĩa |
|---|---|
| `encounterStartAt` | Thời điểm bắt đầu lượt khám |
| `encounterClass` | Mã loại khám |
| `encounterTypeName` | Tên loại khám |
| `organizationName` | Bệnh viện/cơ sở |
| `patientGender` | Giới tính bệnh nhân |
| `ageGroupAtEncounter` | Nhóm tuổi tại lượt khám |

Ví dụ:

```text
Số lượt khám theo tháng và loại khám?
```

Chọn:

- Measure: `EncounterAnalytics.encounterCount`
- Time dimension: `EncounterAnalytics.encounterStartAt`, granularity `month`
- Dimension: `EncounterAnalytics.encounterTypeName`

### 4.3 `DiseaseAnalytics`

Dùng cho condition, chẩn đoán, bệnh thực sự và bệnh mãn tính.

Use cases:

- Chẩn đoán phổ biến nhất.
- Bệnh phổ biến nhất.
- Bệnh theo nhóm tuổi.
- Bệnh theo giới tính.
- Tỷ lệ bệnh mãn tính trong condition cohort.
- Xu hướng bệnh theo thời gian.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `diagnosisEventCount` | Tổng condition event, gồm cả finding/social-history nếu có |
| `diseaseEventCount` | Chỉ condition event được xác định là bệnh thực sự |
| `uniqueDiseasePatients` | Số bệnh nhân có bệnh |
| `uniqueChronicDiseasePatients` | Số bệnh nhân có bệnh mãn tính |
| `averageDiseasesPerDiseasePatient` | Số bệnh trung bình trên bệnh nhân có bệnh |

Dimension thường dùng:

| Dimension | Ý nghĩa |
|---|---|
| `conditionStartDate` | Ngày bắt đầu condition |
| `diagnosisCode` | Mã chẩn đoán |
| `diagnosisName` | Tên chẩn đoán/bệnh |
| `semanticClass` | Lớp ngữ nghĩa |
| `ageGroupAtDiagnosis` | Nhóm tuổi khi chẩn đoán |
| `patientGender` | Giới tính bệnh nhân |

Lưu ý:

- Khi hỏi “bệnh”, dùng metric có chữ `Disease`.
- Khi hỏi “chẩn đoán”, dùng `diagnosisEventCount`.
- `active` và `chronic` phụ thuộc ngày dữ liệu chốt trong product.

Ví dụ:

```text
Top 10 bệnh phổ biến nhất theo số bệnh nhân?
```

Chọn:

- Measure: `DiseaseAnalytics.uniqueDiseasePatients`
- Dimension: `DiseaseAnalytics.diagnosisName`
- Sort: `uniqueDiseasePatients desc`
- Limit: `10`

### 4.4 `MedicationAnalytics`

Dùng cho dòng thuốc được kê, số lần cấp, duration và chi phí thuốc.

Use cases:

- Thuốc được kê nhiều nhất.
- Số bệnh nhân dùng thuốc.
- Tổng chi phí thuốc.
- Thuốc theo nhóm tuổi.
- Thuốc theo lý do kê.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `medicationEventCount` | Số lần kê thuốc/dòng thuốc được kê |
| `uniqueMedicationPatients` | Số bệnh nhân được kê thuốc |
| `totalDispenses` | Tổng số lần cấp thuốc |
| `averageMedicationDurationDays` | Thời gian sử dụng thuốc trung bình |
| `totalMedicationCost` | Tổng chi phí thuốc |

Dimension thường dùng:

| Dimension | Ý nghĩa |
|---|---|
| `medicationStartAt` | Thời điểm bắt đầu thuốc |
| `medicationCode` | Mã thuốc |
| `medicationName` | Tên thuốc |
| `reasonDiagnosisName` | Lý do kê thuốc |
| `ageGroupAtPrescription` | Nhóm tuổi khi kê thuốc |

Lưu ý:

Source không có prescription header. Vì vậy không dùng `medicationEventCount` để gọi là “số đơn thuốc”.

### 4.5 `ObservationAnalytics`

Dùng cho observation, xét nghiệm, vital signs, survey và giá trị số.

Use cases:

- Xét nghiệm phổ biến nhất.
- Số xét nghiệm theo lượt khám liên kết.
- Kết quả numeric trung bình theo mã LOINC và đơn vị.
- Observation theo nhóm tuổi hoặc giới tính.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `observationCount` | Tổng observation mọi category |
| `laboratoryObservationCount` | Tổng observation thuộc nhóm laboratory |
| `uniqueObservedPatients` | Số bệnh nhân có observation |
| `averageNumericValue` | Giá trị số trung bình |
| `minimumNumericValue` | Giá trị số nhỏ nhất |
| `maximumNumericValue` | Giá trị số lớn nhất |

Dimension thường dùng:

| Dimension | Ý nghĩa |
|---|---|
| `measuredAt` | Thời điểm đo |
| `category` | Nhóm observation |
| `observationCode` | Mã observation |
| `observationName` | Tên observation |
| `unit` | Đơn vị đo |
| `valueType` | Kiểu giá trị |

Lưu ý quan trọng:

- “Xét nghiệm” = `laboratoryObservationCount`.
- Không dùng `observationCount` cho câu hỏi xét nghiệm.
- Numeric avg/min/max chỉ có ý nghĩa khi cùng `observationCode`, `unit`, `valueType`.
- Phase 1 chưa có `abnormalRate` vì chưa có reference range.

### 4.6 `ProcedureAnalytics`

Dùng cho procedure event, duration và chi phí procedure.

Use cases:

- Procedure phổ biến nhất.
- Procedure theo nhóm tuổi.
- Procedure theo loại khám liên kết.
- Chi phí procedure.
- Thời gian thực hiện procedure trung bình.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `procedureEventCount` | Tổng procedure event |
| `uniqueProcedurePatients` | Số bệnh nhân có procedure |
| `averageProcedureDurationMinutes` | Thời gian procedure trung bình |
| `totalProcedureCost` | Tổng chi phí procedure |
| `averageProcedureCost` | Chi phí procedure trung bình |

Lưu ý:

- Procedure không mặc định là phẫu thuật.
- Procedure không mặc định là toàn bộ quá trình điều trị.
- Không có treatment success rate ở phase 1.

### 4.7 `HospitalPerformance`

Dùng cho hiệu suất encounter theo bệnh viện/cơ sở.

Use cases:

- Số bệnh nhân theo bệnh viện.
- Số lượt khám theo bệnh viện.
- Thời gian nằm viện trung bình theo bệnh viện.
- Chi phí encounter trung bình theo bệnh viện.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `encounterCount` | Tổng số lượt khám |
| `uniqueEncounterPatients` | Số bệnh nhân được khám |
| `averageLengthOfStayDays` | Thời gian nằm viện trung bình |
| `totalEncounterClaimCost` | Tổng claim cost encounter |
| `averageEncounterClaimCost` | Claim cost trung bình |

Không hỗ trợ ở phase 1:

- Công suất giường bệnh.
- Tỷ lệ tái nhập viện.
- Tỷ lệ chuyển viện.
- Tỷ lệ tử vong theo bệnh viện.

### 4.8 `EncounterCostAnalytics`

Dùng cho chi phí encounter, payer coverage và out-of-pocket.

Use cases:

- Tổng chi phí claim theo bệnh viện.
- Tỷ lệ bảo hiểm chi trả theo payer.
- Out-of-pocket theo loại khám.
- Chi phí trung bình mỗi lượt khám.

Metric chính:

| Metric | Ý nghĩa |
|---|---|
| `totalEncounterClaimCost` | Tổng claim cost ở encounter fact |
| `totalEncounterPayerCoverage` | Tổng bảo hiểm chi trả |
| `totalEncounterOutOfPocket` | Tổng bệnh nhân tự trả |
| `averageEncounterClaimCost` | Claim cost trung bình mỗi encounter |
| `encounterCoverageRate` | Tỷ lệ bảo hiểm chi trả |
| `encounterClaimCostPerPatient` | Claim cost encounter trung bình trên bệnh nhân được khám |

Lưu ý:

- Không cộng encounter cost với medication cost hoặc procedure cost.
- Không có `totalHealthcareCost` ở phase 1.
- `encounterCoverageRate` là ratio of sums `0..1`, không phải trung bình tỷ lệ từng encounter.

## 5. Cách Sử Dụng Cube Playground

Cube Playground mặc định ở:

```text
http://localhost:3000
```

### 5.1 Mở Playground

Sau khi container chạy, mở trình duyệt:

```text
http://localhost:3000
```

Nếu không vào được, kiểm tra Cube API:

```text
http://localhost:4000/readyz
```

### 5.2 Chọn View

Trong panel chọn field, ưu tiên chọn một trong 8 public views:

- `PatientPopulation`
- `EncounterAnalytics`
- `DiseaseAnalytics`
- `MedicationAnalytics`
- `ObservationAnalytics`
- `ProcedureAnalytics`
- `HospitalPerformance`
- `EncounterCostAnalytics`

Không chọn `Base*` members vì đây là lớp internal và không xuất hiện trong public API metadata.

### 5.3 Chọn Measure

Measure là số liệu muốn tính.

Ví dụ:

- Muốn đếm bệnh nhân: chọn `PatientPopulation.patientCount`.
- Muốn đếm lượt khám: chọn `EncounterAnalytics.encounterCount`.
- Muốn tổng chi phí claim: chọn `EncounterCostAnalytics.totalEncounterClaimCost`.

### 5.4 Chọn Dimension

Dimension là chiều phân tích.

Ví dụ:

- Theo giới tính: thêm `patientGender` hoặc `gender`.
- Theo bệnh viện: thêm `organizationName`.
- Theo loại khám: thêm `encounterTypeName`.
- Theo bệnh: thêm `diagnosisName`.

### 5.5 Chọn Time Dimension

Nếu phân tích theo thời gian:

1. Chọn time dimension phù hợp.
2. Chọn granularity: `day`, `week`, `month`, `quarter`, `year`.
3. Chọn date range nếu cần.

Ví dụ lượt khám theo tháng:

- Measure: `EncounterAnalytics.encounterCount`
- Time dimension: `EncounterAnalytics.encounterStartAt`
- Granularity: `month`

### 5.6 Thêm Filter

Filter giúp giới hạn dữ liệu.

Ví dụ:

```text
Chỉ lấy lượt khám nội trú
```

Cách làm:

- Dùng segment `EncounterAnalytics.inpatientEncounters`, hoặc
- Filter `EncounterAnalytics.isInpatient = true` nếu field được expose.

### 5.7 Sắp Xếp Và Giới Hạn Kết Quả

Ví dụ top 10 bệnh phổ biến:

- Measure: `DiseaseAnalytics.uniqueDiseasePatients`
- Dimension: `DiseaseAnalytics.diagnosisName`
- Sort: `uniqueDiseasePatients desc`
- Limit: `10`

### 5.8 Xem Query Và Kết Quả

Playground thường hiển thị:

- Kết quả dạng table/chart.
- Generated query hoặc request payload.
- REST API example.

Bạn có thể dùng payload đó để tích hợp API hoặc test.

## 6. Quy Trình Chọn Field Đúng

Khi nhận một câu hỏi phân tích, làm theo thứ tự:

1. Xác định chủ đề: bệnh nhân, lượt khám, bệnh, thuốc, observation, procedure, chi phí.
2. Chọn đúng public view.
3. Chọn measure tương ứng.
4. Chọn dimension để group/filter.
5. Nếu có thời gian, chọn đúng time dimension.
6. Kiểm tra warning của metric nếu là ratio, distinct count hoặc cost.

Ví dụ:

```text
Chi phí claim trung bình theo bệnh viện và tháng?
```

Phân tích:

- Chủ đề: chi phí encounter.
- View: `EncounterCostAnalytics`.
- Measure: `averageEncounterClaimCost`.
- Dimension: `organizationName`.
- Time dimension: `encounterStartAt`, granularity `month`.

## 7. Các Câu Hỏi Mẫu

### Có bao nhiêu bệnh nhân?

- View: `PatientPopulation`
- Measure: `patientCount`

### Số bệnh nhân theo giới tính?

- View: `PatientPopulation`
- Measure: `patientCount`
- Dimension: `gender`

### Số lượt khám theo tháng?

- View: `EncounterAnalytics`
- Measure: `encounterCount`
- Time dimension: `encounterStartAt`, granularity `month`

### Lượt khám theo bệnh viện?

- View: `EncounterAnalytics`
- Measure: `encounterCount`
- Dimension: `organizationName`

### Top bệnh phổ biến nhất?

- View: `DiseaseAnalytics`
- Measure: `uniqueDiseasePatients`
- Dimension: `diagnosisName`
- Sort desc theo `uniqueDiseasePatients`

### Thuốc được kê nhiều nhất?

- View: `MedicationAnalytics`
- Measure: `medicationEventCount`
- Dimension: `medicationName`
- Sort desc theo `medicationEventCount`

### Xét nghiệm phổ biến nhất?

- View: `ObservationAnalytics`
- Measure: `laboratoryObservationCount`
- Dimension: `observationName`
- Filter/segment: `laboratoryObservations` nếu cần

### Chi phí claim theo payer?

- View: `EncounterCostAnalytics`
- Measure: `totalEncounterClaimCost`
- Dimension: `payerName`

### Tỷ lệ bảo hiểm chi trả theo loại khám?

- View: `EncounterCostAnalytics`
- Measure: `encounterCoverageRate`
- Dimension: `encounterTypeName`

## 8. Những Câu Hỏi Không Hỗ Trợ Ở Phase 1

Không dùng Cube phase 1 để trả lời các câu sau:

| Câu hỏi | Lý do |
|---|---|
| Tỷ lệ tái nhập viện 30 ngày | Chưa có readmission fact |
| Công suất sử dụng giường bệnh | Dataset không có bed capacity |
| Tỷ lệ chuyển viện | Không có transfer disposition |
| Tỷ lệ điều trị thành công | Không có outcome chuẩn |
| Tỷ lệ biến chứng | Không có complication attribution |
| Tỷ lệ xét nghiệm bất thường | Chưa có reference range |
| Tổng chi phí y tế | Encounter/medication/procedure costs có thể overlap |
| Số lượt khám theo khoa | Provider specialty không đồng nghĩa khoa |
| Bệnh đồng mắc thường gặp | Cần co-morbidity aggregate upstream |
| Thuốc thường kê cùng nhau | Cần co-prescription aggregate upstream |

Nếu cần các câu hỏi này, phải bổ sung mart/fact/aggregate ở tầng `product` trước rồi mới expose vào Cube.

## 9. REST API Cơ Bản

Cube REST API mặc định:

```text
http://localhost:4000/cubejs-api/v1/load
```

Ví dụ payload query tổng lượt khám:

```json
{
  "measures": ["EncounterAnalytics.encounterCount"]
}
```

Ví dụ payload lượt khám theo tháng:

```json
{
  "measures": ["EncounterAnalytics.encounterCount"],
  "timeDimensions": [
    {
      "dimension": "EncounterAnalytics.encounterStartAt",
      "granularity": "month"
    }
  ]
}
```

Ví dụ payload top bệnh:

```json
{
  "measures": ["DiseaseAnalytics.uniqueDiseasePatients"],
  "dimensions": ["DiseaseAnalytics.diagnosisName"],
  "order": {
    "DiseaseAnalytics.uniqueDiseasePatients": "desc"
  },
  "limit": 10
}
```

## 10. Troubleshooting

### Lỗi `Can't find join path`

Nguyên nhân thường gặp:

- Query trực tiếp `Base*` cubes.
- Trộn metric từ nhiều fact khác grain.
- Chọn field từ nhiều public views trong cùng query.

Cách xử lý:

- Chỉ dùng một public view cho một câu hỏi.
- Không dùng `Base*` members.
- Nếu cần kết hợp nhiều fact, tạo mart/aggregate upstream trước.

### Lỗi `CubeStore connection failed 127.0.0.1:3030`

Phase 1 chưa dùng Cube Store. Đảm bảo Compose dùng:

```text
CUBEJS_EXTERNAL_DEFAULT=false
```

Sau khi sửa Compose, recreate container Cube.

### Lỗi `Continue wait`

Cube đang xử lý query hoặc cache chưa warm. Test integration đã retry lỗi này. Với Playground, chờ thêm hoặc giảm phạm vi query.

### Query quá chậm

Gợi ý:

- Chọn ít dimension hơn.
- Thêm date range.
- Tránh high-cardinality text dimension nếu không cần.
- Với observation numeric, filter một `observationCode` và `unit`.
- Sau khi workload ổn định, cân nhắc pre-aggregations.

## 11. Checklist Khi Tạo Query

- [ ] Tôi đã chọn đúng public view.
- [ ] Tôi không dùng `Base*` members.
- [ ] Measure thuộc đúng chủ đề câu hỏi.
- [ ] Dimension không đến từ fact khác grain.
- [ ] Time dimension đúng business meaning.
- [ ] Ratio/distinct count không bị cộng thủ công qua nhiều nhóm.
- [ ] Cost không cộng chồng giữa encounter, medication và procedure.
- [ ] Observation numeric có code và unit rõ ràng.
