# Phân Tích Chuyên Sâu Bộ Dữ Liệu Synthea Synthetic Patient Data

## 1. Tổng Quan

**Synthea** là một công cụ mã nguồn mở (open-source) sinh dữ liệu bệnh nhân tổng hợp (synthetic patient data), mô phỏng toàn bộ vòng đời y tế của bệnh nhân từ khi sinh đến khi tử vong. Dữ liệu được sinh ra dựa trên các mô hình bệnh lý thực tế, đảm bảo tính thực tế cao về mặt lâm sàng nhưng không chứa dữ liệu cá nhân thật (fully de-identified). Tên, SSN, địa chỉ đều là dữ liệu giả mạo (fabricated).

### Lĩnh vực mô phỏng:
- **Chăm sóc sức khỏe ban đầu & chuyên khoa**: Khám định kỳ (wellness), khám bệnh, cấp cứu, nội trú
- **Hệ thống thanh toán y tế Hoa Kỳ**: Bảo hiểm (Medicare, Medicaid, tư nhân), claim, transaction
- **Dược phẩm & Xét nghiệm**: Kê đơn, miễn dịch, xét nghiệm, chẩn đoán hình ảnh
- **Bệnh lý mạn tính & cấp tính**: Tim mạch, tiểu đường, hô hấp, dị ứng...

### Quy mô bộ dữ liệu hiện tại:
| Tổng quan | Số lượng |
|-----------|----------|
| Số file CSV | 18 |
| Tổng số bản ghi | ~1.8 triệu |
| Số bệnh nhân | 1,164 |
| Số lượt khám | 61,460 |
| Số claim | 117,890 |
| Số claim transactions | 711,239 |
| Khoảng thời gian | ~1911 - 2026 (dựa trên birthdate/deathdate) |

---

## 2. Mô Hình Dữ Liệu Tổng Thể

```
┌─────────────────────────────────────────────────────────────────┐
│                    PATIENTS (1,164)                              │
│                    Bệnh nhân - Hub table                         │
└──┬──────────┬──────────┬──────────┬──────────┬──────────────────┘
   │          │          │          │          │
   ▼          ▼          ▼          ▼          ▼
┌─────────┐┌─────────┐┌─────────┐┌─────────┐┌─────────┐
│ENCOUNTER││CONDITION││MEDICATIO││OBSERVATI││PROCEDURE│
│61,460   ││38,095   ││56,431   ││531,145  ││83,824   │
└────┬────┘└─────────┘└─────────┘└─────────┘└─────────┘
     │
     ├── organizations (1,128)
     ├── providers (5,057)
     ├── payers (11)
     │
     ├── immunizations (17,010)
     ├── allergies (795)
     ├── careplans (3,932)
     ├── devices (90)
     ├── imaging_studies (151,638)
     ├── supplies (1,574)
     │
     └── claims (117,890) → claims_transactions (711,239)
         payer_transitions (53,102)
```

---

## 3. Phân Tích Chi Tiết Từng Bảng

---

### 3.1. patients.csv — Hồ Sơ Bệnh Nhân

**Vai trò:** Bảng trung tâm (hub table) của toàn bộ mô hình dữ liệu. Mọi bảng khác đều tham chiếu đến bảng này qua `PATIENT` hoặc `PATIENTID`.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 1,164 |
| Số cột | 25 |
| Khóa chính | `Id` (UUID - unique per row) |
| Số bệnh nhân có DEATHDATE | 163 (14.0%) |

#### Phân tích từng cột

| # | Cột | Kiểu thực tế | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|-------------|--------|---------|-------------------|
| 1 | `Id` | UUID | 1,164 | 0% | **Khóa chính.** UUID v4, định danh duy nhất cho mỗi bệnh nhân. Dùng làm FK trong tất cả các bảng khác. |
| 2 | `BIRTHDATE` | DATE (YYYY-MM-DD) | 1,160 | 0% | Ngày sinh. Range: 1911-07-14 → 2021-09-24. Dữ liệu trải dài ~110 năm mô phỏng. |
| 3 | `DEATHDATE` | DATE hoặc rỗng | 163 | 86.0% | Ngày tử vong. NULL/rỗng = bệnh nhân còn sống. Tỷ lệ tử vong 14% phản ánh dân số già. |
| 4 | `SSN` | String (999-XX-XXXX) | 1,163 | 0% | Số an sinh xã hội Hoa Kỳ, đã được làm giả. Luôn có giá trị. |
| 5 | `DRIVERS` | String hoặc rỗng | ~950 | ~18% | Số giấy phép lái xe. Rỗng với trẻ em. |
| 6 | `PASSPORT` | String hoặc rỗng | ~948 | ~19% | Số hộ chiếu. Rỗng với người không có passport. |
| 7 | `PREFIX` | String hoặc rỗng | ~887 | ~24% | Danh xưng (Mr./Mrs./Ms./Dr.). Rỗng với trẻ em. |
| 8 | `FIRST` | String | ~1,163 | 0% | Tên (đã làm giả). Ví dụ: `Damon455`, `Thi53` — Synthea gắn số ngẫu nhiên vào tên để đảm bảo unique. |
| 9 | `LAST` | String | ~1,163 | 0% | Họ. Ví dụ: `Langosh790`, `Wunsch504`. |
| 10 | `SUFFIX` | String hoặc rỗng | ~200 | ~0% | Hậu tố tên (Jr./Sr./III). Hầu hết rỗng. |
| 11 | `MAIDEN` | String hoặc rỗng | 16 | 98.6% | Họ thời con gái. Chỉ có ở phụ nữ đã kết hôn. 16 giá trị khác rỗng. |
| 12 | `MARITAL` | String hoặc rỗng | ~331 | 71.6% | **Tình trạng hôn nhân.** 832/1164 dòng rỗng. Đây là điểm yếu của bộ dữ liệu — Synthea không phổ cập trường này. Giá trị không rỗng: chủ yếu là tên (có thể lỗi data generation). |
| 13 | `RACE` | String | 2 | 0% | **Chủng tộc:** `white` (625 dòng, 53.7%), `M` (384 dòng, 33.0%), `S` (154 dòng, 13.2%). Lưu ý: `M` và `S` không phải mã chủng tộc chuẩn — có thể là lỗi hoặc viết tắt (Mixed, Samoan...). |
| 14 | `ETHNICITY` | String | 2 | 0% | **Dân tộc:** `nonhispanic` (1,058; 90.9%), `hispanic` (105; 9.0%). Phù hợp với đặc điểm dân số Massachusetts. |
| 15 | `GENDER` | String | 2 | 0% | **Giới tính:** `F` (616; 53.0%), `M` (547; 47.0%). Phân bố tương đối cân bằng. |
| 16 | `BIRTHPLACE` | String | 1,163 | 0% | Nơi sinh. Định dạng: `{City} {State} US`. Ví dụ: `Middleborough Massachusetts US`. |
| 17 | `ADDRESS` | String | 1,163 | 0% | Địa chỉ nhà. Ví dụ: `620 Lynch Tunnel Apt 0`. Dữ liệu giả mạo. |
| 18 | `CITY` | String | 341 | 0% | Thành phố cư trú. Đa dạng, tập trung ở Massachusetts. |
| 19 | `STATE` | String | 1 | 0% | **Bang:** 100% là `Massachusetts`. Phù hợp với cấu hình Synthea mặc định. |
| 20 | `COUNTY` | String | 13 | 0% | Quận/hạt. Top: Middlesex (241), Suffolk (136), Essex (132), Norfolk (123). |
| 21 | `ZIP` | String | 223 | 46.9% | Mã bưu điện. **Gần 47% rỗng** — đây là điểm dữ liệu cần chú ý khi phân tích địa lý. |
| 22 | `LAT` | Numeric | 1,163 | 0% | Vĩ độ (đã làm nhiễu - fuzzed). Mỗi bệnh nhân có tọa độ riêng. |
| 23 | `LON` | Numeric | 1,163 | 0% | Kinh độ (đã làm nhiễu). |
| 24 | `HEALTHCARE_EXPENSES` | Numeric | 1,163 | 0% | **Tổng chi phí y tế** của bệnh nhân trong suốt cuộc đời. Range: $0.0 → $2,767,934.96. Có 95 bệnh nhân có chi phí $0 (trẻ sơ sinh chưa có encounter). |
| 25 | `HEALTHCARE_COVERAGE` | Numeric | 1,036 | 0% | **Tổng bảo hiểm chi trả** của bệnh nhân. Range: $0.0 → ~$2.7M. 95 bệnh nhân có $0 coverage. |

#### Phân bố dữ liệu quan trọng

| Biến | Phân bố |
|------|---------|
| **Age (tính đến 2026)** | Range: ~5 tuổi → ~115 tuổi. Trung bình: ~40-50 tuổi |
| **Gender ratio** | 53% Nữ, 47% Nam |
| **Race** | 54% white, 33% (M), 13% (S) — race coding không chuẩn |
| **Deceased** | 14% đã tử vong, 86% còn sống hoặc chưa có deathdate |
| **Healthcare Expenses** | Median ~$35K, mean ~$85K (phân bố lệch phải do bệnh nhân già) |

---

### 3.2. encounters.csv — Lượt Khám

**Vai trò:** Fact table trung tâm. Mỗi dòng là một lần bệnh nhân tương tác với hệ thống y tế. Hầu hết các sự kiện lâm sàng (conditions, medications, procedures, observations...) đều được ghi nhận trong một encounter cụ thể.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 61,460 |
| Số cột | 15 |
| Trung bình encounter/patient | ~52.8 |
| Số encounter class | 6 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `Id` | UUID | 61,460 | 0% | **Khóa chính.** UUID định danh duy nhất mỗi encounter. Dùng làm FK trong conditions, medications, procedures, observations, immunizations, etc. |
| 2 | `START` | TIMESTAMP (ISO 8601) | 58,419 | 0% | Thời điểm bắt đầu encounter. Range: ~1920 → 2026. |
| 3 | `STOP` | TIMESTAMP | 58,805 | 0% | Thời điểm kết thúc encounter. Luôn sau START. |
| 4 | `PATIENT` | UUID (FK→patients) | 1,163 | 0% | Bệnh nhân liên quan. Top patient có 1,563 encounters (~2.5% dân số). |
| 5 | `ORGANIZATION` | UUID (FK→organizations) | 1,122 | 0% | Cơ sở y tế thực hiện encounter. |
| 6 | `PROVIDER` | UUID (FK→providers) | 1,123 | 0% | Bác sĩ/nhân viên y tế phụ trách encounter. 1:1 với organization trong hầu hết trường hợp. |
| 7 | `PAYER` | UUID (FK→payers) | 10 | 0% | **Đơn vị bảo hiểm chi trả** cho encounter này. Có 10 payer unique. |
| 8 | `ENCOUNTERCLASS` | String | 6 | 0% | **Loại lượt khám.** Xem phân bố bên dưới. |
| 9 | `CODE` | String (SNOMED CT) | 50 | 0% | Mã thủ thuật/lý do khám. Top: `162673000` (General examination) x 19,374 lần. |
| 10 | `DESCRIPTION` | String | 59 | 0% | Mô tả encounter. Top: "General examination of patient" (19,374), "Encounter for check up" (4,778), "Well child visit" (4,507). |
| 11 | `BASE_ENCOUNTER_COST` | Numeric | **2** | 0% | **Chi phí cơ bản.** Chỉ có 2 giá trị: `$129.16` (69% encounters) và `$77.49` (31%). Đây là giá cố định mô phỏng của Synthea, không phản ánh chi phí thực. |
| 12 | `TOTAL_CLAIM_COST` | Numeric | 25,582 | 0% | **Tổng chi phí claim** cho encounter này. Range: $77.49 → hàng chục nghìn USD. Đa dạng hơn BASE_COST vì đã cộng thêm chi phí các thủ thuật, thuốc, xét nghiệm trong encounter. |
| 13 | `PAYER_COVERAGE` | Numeric | 7,580 | 0% | **Số tiền bảo hiểm chi trả. Cảnh báo:** 42,979/61,460 encounters (69.9%) có coverage = $0.00! Điều này có nghĩa phần lớn chi phí do bệnh nhân tự trả — không thực tế với hệ thống y tế Mỹ có bảo hiểm. |
| 14 | `REASONCODE` | String (SNOMED CT) | 104 | 74.0% | Mã lý do khám. 74% rỗng — encounter thường không có lý do được mã hóa. |
| 15 | `REASONDESCRIPTION` | String | 104 | 74.0% | Mô tả lý do khám. Cùng tỷ lệ rỗng với REASONCODE. |

#### Phân bố ENCOUNTERCLASS

| Loại encounter | Số lượng | % | Ý nghĩa | Ghi chú |
|----------------|----------|---|---------|---------|
| `wellness` | 24,038 | 39.1% | Khám sức khỏe định kỳ | Preventive care, annual checkup |
| `ambulatory` | 20,124 | 32.7% | Khám ngoại trú thông thường | Routine office visit |
| `outpatient` | 10,837 | 17.6% | Ngoại trú chuyên khoa | Specialist visit, hospital outpatient |
| `urgentcare` | 2,564 | 4.2% | Khám khẩn cấp | Urgent care center |
| `emergency` | 2,168 | 3.5% | Cấp cứu | ER visit — chi phí cao, thời gian ngắn |
| `inpatient` | 1,728 | 2.8% | Nội trú | Hospital admission — thời gian dài, chi phí cao nhất |

**Lưu ý:** Thiếu các loại `home` (chăm sóc tại nhà) và `virtual` (telehealth) trong bộ dữ liệu này — có thể do phiên bản Synthea hoặc cấu hình module bệnh.

#### Tính toán quan trọng từ encounter

| Chỉ số | Công thức | Giá trị mẫu |
|--------|-----------|-------------|
| **Encounter duration** | `STOP - START` | Thường 15 phút (wellness/ambulatory), vài ngày (inpatient) |
| **Patient out-of-pocket** | `TOTAL_CLAIM_COST - PAYER_COVERAGE` | Trung bình ~$250 |
| **Coverage rate** | `PAYER_COVERAGE / TOTAL_CLAIM_COST * 100` | Thấp bất thường (~30%) do 70% encounters có coverage = 0 |

---

### 3.3. conditions.csv — Chẩn Đoán

**Vai trò:** Ghi nhận tất cả chẩn đoán và tình trạng sức khỏe của bệnh nhân. Một condition có thể kéo dài nhiều năm (mãn tính) hoặc chỉ vài ngày (cấp tính).

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 38,095 |
| Số cột | 6 |
| Số mã SNOMED CT unique | 202 |
| Tỷ lệ condition đang active (STOP IS NULL) | 21.4% (8,158 rows) |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `START` | DATE | 12,995 | 0% | Ngày bắt đầu mắc bệnh/chẩn đoán. Top ngày: 2014-02-03 (54 lần). |
| 2 | `STOP` | DATE hoặc rỗng | 11,508 | 21.4% | Ngày kết thúc. **NULL = bệnh đang diễn tiến (active)**. Đây là cột quan trọng để phân biệt active/resolved. |
| 3 | `PATIENT` | UUID | 1,147 | 0% | Bệnh nhân. 17/1,164 bệnh nhân không có condition nào được ghi nhận. |
| 4 | `ENCOUNTER` | UUID | 26,904 | 0% | Encounter nơi chẩn đoán được ghi nhận. Một encounter có thể có nhiều condition. |
| 5 | `CODE` | String (SNOMED CT) | 202 | 0% | Mã SNOMED CT của chẩn đoán. Top 5: `160903007` (Full-time employment - 13,805), `73595000` (Stress - 5,137), `160904001` (Part-time employment - 2,426). |
| 6 | `DESCRIPTION` | String | 204 | 0% | Mô tả chẩn đoán bằng tiếng Anh. |

#### Cảnh báo quan trọng về conditions

**Dữ liệu conditions trong Synthea bao gồm cả "social history findings" — KHÔNG phải là bệnh lý!** Cụ thể:

| Mã SNOMED | Mô tả | Số lượng | Loại thực tế |
|------------|-------|----------|-------------|
| `160903007` | Full-time employment (finding) | 13,805 (36.2%) | **Social history — không phải bệnh** |
| `73595000` | Stress (finding) | 5,137 (13.5%) | Tình trạng tâm lý xã hội |
| `160904001` | Part-time employment (finding) | 2,426 (6.4%) | **Social history** |
| `422650009` | Social isolation (finding) | 1,243 (3.3%) | Social history |
| `444814009` | Viral sinusitis (disorder) | 1,233 (3.2%) | **Đây mới là bệnh thực sự** |

**Khoảng 50% dữ liệu conditions là social/finding, không phải diagnosis!** Khi xây dựng data warehouse, cần phân loại rõ ràng giữa:
- **Finding (phát hiện)** — bao gồm social history, lifestyle
- **Disorder (rối loạn/bệnh)** — bệnh thực sự cần điều trị
- **Active vs Resolved** — dựa trên STOP IS NULL

#### Top conditions bệnh lý thực sự (disorders):

Qua phân tích mô tả có chứa "(disorder)":
- Acute bronchitis, Viral sinusitis, Prediabetes, Hypertension, Hyperlipidemia, Diabetes, Otitis media, Allergic rhinitis, Laceration...

---

### 3.4. medications.csv — Thuốc & Đơn Thuốc

**Vai trò:** Ghi nhận tất cả thuốc được kê đơn, bao gồm chi phí, số lần cấp phát (dispenses), và bảo hiểm chi trả.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 56,431 |
| Số cột | 13 |
| Số mã RxNorm unique | 170 |
| Tỷ lệ đơn thuốc đang active (STOP IS NULL) | 4.8% (2,688 rows) |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `START` | TIMESTAMP | 25,749 | 0% | Thời điểm bắt đầu kê đơn. |
| 2 | `STOP` | TIMESTAMP hoặc rỗng | 23,895 | 4.8% | Thời điểm ngừng thuốc. NULL = đang tiếp tục dùng thuốc (thường gặp ở thuốc điều trị mạn tính). |
| 3 | `PATIENT` | UUID | 1,117 | 0% | Bệnh nhân. 47/1,164 bệnh nhân không có medication nào. |
| 4 | `PAYER` | UUID | 10 | 0% | Đơn vị bảo hiểm chi trả tiền thuốc. |
| 5 | `ENCOUNTER` | UUID | 26,871 | 0% | Encounter nơi thuốc được kê đơn. |
| 6 | `CODE` | String (RxNorm) | 170 | 0% | Mã RxNorm của thuốc. Top: `314076` (lisinopril 10mg - 8,166), `310798` (HCTZ 25mg - 7,509), `308136` (amlodipine 2.5mg - 5,942). |
| 7 | `DESCRIPTION` | String | 176 | 0% | Tên thuốc chi tiết. Phản ánh đúng bệnh lý phổ biến: tim mạch (lisinopril, HCTZ, amlodipine), tiểu đường (insulin, metformin). |
| 8 | `BASE_COST` | Numeric | 19,184 | 0% | **Chi phí đơn vị thuốc.** Phần lớn là $0.01-$0.02 (thuốc generic giá rẻ), một số đắt như insulin $263.49. |
| 9 | `PAYER_COVERAGE` | Numeric | 5,911 | 0% | **Số tiền bảo hiểm chi trả. Cảnh báo:** 48,918/56,431 (86.7%) có coverage = $0.00! Điều này giải thích tại sao coverage rate ở encounter cũng thấp. |
| 10 | `DISPENSES` | Integer | 430 | 0% | **Số lần cấp phát.** Top: 12 lần/course (16,358; 29%), 1 lần (14,761; 26%), 371 lần (9,810; 17% — thuốc mạn tính kéo dài ~30 năm). |
| 11 | `TOTALCOST` | Numeric | 22,852 | 0% | **Tổng chi phí = BASE_COST × DISPENSES.** Range: $0.01 → hàng chục nghìn USD. Top: $7.42 (9,700 đơn), $790.47 (2,602 đơn của insulin). |
| 12 | `REASONCODE` | String (SNOMED CT) | 45 | 27.4% | Mã chẩn đoán lý do kê đơn. Top: `59621000` (Hypertension - 21,703, 38.5%), `44054006` (Diabetes - 7,064), `233678006` (Childhood asthma - 4,608). |
| 13 | `REASONDESCRIPTION` | String | 45 | 27.4% | Mô tả lý do kê đơn. |

#### Top thuốc được kê nhiều nhất

| Mã RxNorm | Tên thuốc | Số đơn | Điều trị bệnh gì |
|-----------|-----------|--------|-----------------|
| `314076` | lisinopril 10 MG | 8,166 | Tăng huyết áp |
| `310798` | Hydrochlorothiazide 25 MG | 7,509 | Tăng huyết áp |
| `308136` | amLODIPine 2.5 MG | 5,942 | Tăng huyết áp |
| `106892` | Insulin human 70/30 [Humulin] | 4,068 | Tiểu đường |
| `860975` | Metformin HCl 500 MG ER | 2,996 | Tiểu đường |

**Insight:** Bộ 3 thuốc huyết áp (lisinopril + HCTZ + amlodipine) chiếm ~38% tổng đơn thuốc — phản ánh mô hình bệnh tim mạch phổ biến trong Synthea.

#### Chỉ số quan trọng

| Chỉ số | Công thức/Giá trị |
|--------|------------------|
| **Drug cost per day** | `TOTALCOST / DATEDIFF(STOP, START)` (khi có STOP) |
| **Medication adherence** | `DISPENSES / expected_refills` (cần tính expected) |
| **Generic vs Brand** | Dựa trên mô tả (generic thường có dạng "tên_hoạt_chất strength MG") |

---

### 3.5. observations.csv — Xét Nghiệm & Chỉ Số

**Vai trò:** Bảng lớn nhất trong dataset (531K rows). Ghi nhận mọi kết quả đo lường lâm sàng: vital signs (huyết áp, BMI, nhịp tim...), lab results (máu, nước tiểu...), surveys (đánh giá đau, trầm cảm...).

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 531,145 |
| Số cột | 9 |
| Số mã LOINC unique | 234 |
| Trung bình observation/patient | ~456 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `DATE` | TIMESTAMP | 63,811 | 0% | Thời điểm đo/xét nghiệm. |
| 2 | `PATIENT` | UUID | 1,163 | 0% | Bệnh nhân. Mọi bệnh nhân đều có ít nhất 1 observation. |
| 3 | `ENCOUNTER` | UUID | 21,025 | **6.0%** | Encounter liên quan. **6% observations không gắn với encounter** (có thể là self-reported, telehealth, hoặc lỗi). |
| 4 | `CATEGORY` | String | 8 | **6.0%** | **Loại observation.** Cùng tỷ lệ rỗng với ENCOUNTER. Xem phân bố bên dưới. |
| 5 | `CODE` | String (LOINC) | 234 | 0% | Mã LOINC. Top: `72514-3` (Pain severity - 14,537), `8462-4` (Diastolic BP - 14,467), `8480-6` (Systolic BP - 14,467). |
| 6 | `DESCRIPTION` | String | 247 | 0% | Mô tả observation. |
| 7 | `VALUE` | String (text hoặc number) | 6,804 | 0% | **Kết quả đo.** Đây là cột phức tạp nhất: chứa cả text ("Yes"/"No") và số ("120.5"). Cần đọc cùng TYPE để parse chính xác. |
| 8 | `UNITS` | String | 45 | 34.7% | Đơn vị đo. Rỗng với observation dạng text/survey. |
| 9 | `TYPE` | String | 2 | 0% | **Kiểu giá trị:** `numeric` (331,164; 62.3%) hoặc `text` (199,981; 37.7%). Đây là cột quyết định cách parse VALUE. |

#### Phân bố CATEGORY

| Category | Số lượng | % | Mô tả | Ví dụ |
|----------|----------|---|------|-------|
| `survey` | 218,284 | 41.1% | Bảng câu hỏi, đánh giá | PHQ-9 (trầm cảm), Pain severity, Fall risk |
| `laboratory` | 163,502 | 30.8% | Xét nghiệm lab | Glucose, HbA1c, Cholesterol, eGFR |
| `vital-signs` | 116,274 | 21.9% | Chỉ số sinh tồn | Blood Pressure, BMI, Heart Rate, Height, Weight |
| `exam` | 508 | 0.1% | Thăm khám lâm sàng | Physical exam findings |
| `procedure` | 467 | 0.1% | Kết quả thủ thuật | Procedure outcomes |
| `social-history` | 378 | 0.1% | Tiền sử xã hội | Tobacco use, Alcohol use |
| `imaging` | 42 | <0.01% | Kết quả chẩn đoán hình ảnh | Imaging findings |
| `therapy` | 27 | <0.01% | Kết quả trị liệu | Therapy outcomes |

#### Top observations theo LOINC

| Mã LOINC | Mô tả | CATEGORY | TYPE | Tần suất sử dụng |
|-----------|-------|----------|------|-----------------|
| `72514-3` | Pain severity 0-10 verbal numeric rating | survey | numeric | 14,537 |
| `8462-4` | Diastolic Blood Pressure | vital-signs | numeric | 14,467 |
| `8480-6` | Systolic Blood Pressure | vital-signs | numeric | 14,467 |
| `29463-7` | Body Weight | vital-signs | numeric | 13,275 |
| `8867-4` | Heart rate | vital-signs | numeric | 13,014 |
| `8302-2` | Body Height | vital-signs | numeric | 9,980 |
| `39156-5` | Body Mass Index | vital-signs | numeric | 9,954 |
| `72166-2` | Tobacco smoking status | social-history | text | ~5,000 |
| `55284-4` | Blood Pressure | vital-signs | text (composite) | ~4,000 |

#### Cảnh báo khi xử lý observations

1. **VALUE là STRING chứa cả số và text**: Cần parse dựa trên TYPE. Nếu TYPE='numeric', cast qua NUMERIC. Nếu TYPE='text', giữ nguyên.
2. **6% observations không có ENCOUNTER**: Cần quyết định có loại bỏ hay không khi join.
3. **Survey observations chiếm 41%**: Đây là các đánh giá chủ quan (đau, trầm cảm, hút thuốc), không phải xét nghiệm khách quan.
4. **Blood Pressure**: Xuất hiện cả dạng numeric riêng lẻ (systolic/diastolic) và text tổng hợp (ví dụ: "120/80 mmHg").

---

### 3.6. procedures.csv — Thủ Thuật Y Tế

**Vai trò:** Ghi nhận mọi can thiệp/thủ thuật y khoa: từ đơn giản (đo huyết áp) đến phức tạp (phẫu thuật).

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 83,824 |
| Số cột | 9 |
| Số mã SNOMED CT unique | 170 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `START` | TIMESTAMP | 64,956 | 0% | Thời điểm bắt đầu thủ thuật. |
| 2 | `STOP` | TIMESTAMP | 70,885 | 0% | Thời điểm kết thúc. Thường sau START 15 phút. |
| 3 | `PATIENT` | UUID | 1,162 | 0% | Bệnh nhân. |
| 4 | `ENCOUNTER` | UUID | 25,854 | 0% | Encounter nơi thực hiện thủ thuật. |
| 5 | `CODE` | String (SNOMED CT) | 170 | 0% | Mã thủ thuật. Top: `710824005` (Assessment of health needs - 8,901), `171207006` (Depression screening - 8,198), `454711000124102` (PHQ-2 depression screening - 6,940). |
| 6 | `DESCRIPTION` | String | 178 | 0% | Mô tả thủ thuật. |
| 7 | `BASE_COST` | Numeric | 31,029 | 0% | Chi phí thủ thuật. **61.5% procedures có BASE_COST = $516.65** (giá cố định Synthea). |
| 8 | `REASONCODE` | String | 48 | 75.4% | Mã lý do thực hiện thủ thuật. 75% rỗng. |
| 9 | `REASONDESCRIPTION` | String | 48 | 75.4% | Mô tả lý do. |

#### Top procedures

| Mã | Mô tả | Số lượng | Loại |
|----|-------|----------|------|
| `710824005` | Assessment of health and social care needs | 8,901 | Đánh giá tổng quát |
| `171207006` | Depression screening | 7,727 | Screening |
| `454711000124102` | Depression screening using PHQ-2 | 6,940 | Screening |
| `428211000124100` | Assessment of substance use | 6,199 | Screening |
| `430193006` | Medication Reconciliation | 6,032 | Quản lý thuốc |

**Insight:** Procedures trong Synthea chủ yếu là screening (tầm soát), assessment (đánh giá) và counseling — không phải phẫu thuật xâm lấn. Điều này phù hợp với dân số chủ yếu khám ngoại trú.

---

### 3.7. claims.csv — Yêu Cầu Thanh Toán Bảo Hiểm

**Vai trò:** Mô phỏng hệ thống billing của y tế Hoa Kỳ. Mỗi claim là một yêu cầu gửi đến insurance payer để thanh toán chi phí encounter.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 117,890 |
| Số cột | **31** |
| Tỷ lệ claim CLOSED | 99.9% (117,732/117,890) |

#### Phân tích cấu trúc claim

Claims có cấu trúc phức tạp với **3 bộ trạng thái** cho primary (1), secondary (2), và patient (P):

```
┌──────────────────────────────────────────────────────────┐
│  CLAIM                                                    │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ PRIMARY (1)    │ SECONDARY (2)    │ PATIENT (P)      │ │
│  │ ─────────────  │ ───────────────  │ ───────────────  │ │
│  │ STATUS1        │ STATUS2          │ STATUSP          │ │
│  │ OUTSTANDING1   │ OUTSTANDING2     │ OUTSTANDINGP     │ │
│  │ LASTBILLEDDATE1│ LASTBILLEDDATE2  │ LASTBILLEDDATEP  │ │
│  └─────────────────────────────────────────────────────┘ │
│  HEALTHCARECLAIMTYPEID1 (primary claim type)              │
│  HEALTHCARECLAIMTYPEID2 (secondary claim type)            │
└──────────────────────────────────────────────────────────┘
```

#### Phân tích từng cột chính

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `Id` | UUID | 117,890 | 0% | **Khóa chính.** Định danh claim. |
| 2 | `PATIENTID` | UUID | 1,163 | 0% | Bệnh nhân. |
| 3 | `PROVIDERID` | UUID | 1,123 | 0% | Provider gửi claim. |
| 4 | `PRIMARYPATIENTINSURANCEID` | UUID hoặc "0" | 11 | 0% | **Bảo hiểm chính.** "0" với 25,967 claims (22%) → có thể là self-pay hoặc chưa gán. |
| 5 | `SECONDARYPATIENTINSURANCEID` | UUID hoặc "0" | 8 | 0% | **Bảo hiểm phụ.** "0" với 103,719 claims (88%) → hầu hết không có secondary insurance. |
| 6 | `DEPARTMENTID` | Integer | 7 | 0% | Khoa/phòng. Top: 20 (47,558), 1 (28,480), 2 (26,379). |
| 7 | `PATIENTDEPARTMENTID` | Integer | 7 | 0% | Khoa/phòng từ góc nhìn bệnh nhân. Trùng DEPARTMENTID. |
| 8-15 | `DIAGNOSIS1`..`DIAGNOSIS8` | String | 176/127/64/... | 0%→~100% | **Mã chẩn đoán (ICD-10-CM hoặc SNOMED).** DIAGNOSIS1 luôn có, DIAGNOSIS2 có 24.2%, từ DIAGNOSIS3 trở đi gần như rỗng (94-100%). |
| 16 | `REFERRINGPROVIDERID` | UUID | 0 | **100%** | **Luôn rỗng** — không có dữ liệu provider giới thiệu. |
| 17 | `APPOINTMENTID` | UUID | 61,459 | 0% | **Liên kết đến encounter.** Đây chính là encounter ID! |
| 18 | `CURRENTILLNESSDATE` | TIMESTAMP | 52,914 | 0% | Ngày khởi phát bệnh hiện tại. Gần giống SERVICEDATE. |
| 19 | `SERVICEDATE` | TIMESTAMP | 58,419 | 0% | **Ngày thực hiện dịch vụ.** Trùng với encounter START. |
| 20 | `SUPERVISINGPROVIDERID` | UUID | 1,123 | 0% | Provider giám sát. Trùng PROVIDERID trong hầu hết trường hợp. |
| 21-23 | `STATUS1`, `STATUS2`, `STATUSP` | String | 2 | 0%/88%/0% | **Trạng thái claim:** 99.9% `CLOSED` (đã xử lý xong), 0.1% `BILLED` (mới gửi). STATUS2 rỗng 88% (không có secondary). |
| 24-26 | `OUTSTANDING1`, `OUTSTANDING2`, `OUTSTANDINGP` | Numeric | 2 | 0%/88%/0% | **Số tiền còn nợ:** Gần như luôn = 0 (đã thanh toán hết). Điều này gây nghi ngờ — trong thực tế luôn có outstanding balance. |
| 27-29 | `LASTBILLEDDATE1/2/P` | TIMESTAMP | 58,817/5,692/58,817 | 0%/88%/0% | Ngày gửi bill cuối cùng. |
| 30 | `HEALTHCARECLAIMTYPEID1` | Integer | 2 | 0% | Loại claim chính: `2` (69,039; institutional/professional), `1` (48,850; physician). |
| 31 | `HEALTHCARECLAIMTYPEID2` | Integer | 3 | 0% | Loại claim phụ: `0` (103,727; không có), `2` (10,186), `1` (3,976). |

#### Lưu ý quan trọng

- **APPOINTMENTID = Encounter ID**: Đây là cầu nối chính giữa claims và encounters.
- **OUTSTANDING luôn = 0**: Dữ liệu không mô phỏng nợ xấu/overdue — đây là hạn chế của Synthea.
- **DIAGNOSIS2-8 rỗng nhiều**: Chỉ 24% claims có diagnosis thứ 2, hầu như không có từ diagnosis thứ 3 trở đi.
- **STATUS gần như 100% CLOSED**: Không có claim bị từ chối (denied) hay đang chờ (pending) — không thực tế.

---

### 3.8. claims_transactions.csv — Giao Dịch Claim Chi Tiết

**Vai trò:** Chi tiết hóa từng claim thành các giao dịch tài chính cụ thể (charge, payment, adjustment, transfer). Đây là bảng lớn nhất với 711K dòng.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 711,239 |
| Số cột | **33** |
| Trung bình transaction/claim | ~6.0 |
| Số loại transaction | 4 |

#### Phân tích từng cột chính

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `ID` | UUID | 711,239 | 0% | Khóa chính transaction. |
| 2 | `CLAIMID` | UUID (FK→claims) | 117,889 | 0% | Claim cha. |
| 3 | `CHARGEID` | Integer | 711,239 | 0% | ID dòng charge (sequence number). |
| 4 | `PATIENTID` | UUID | 1,163 | 0% | Bệnh nhân. |
| 5 | `TYPE` | String | 4 | 0% | **Loại giao dịch.** Xem phân bố bên dưới. |
| 6 | `AMOUNT` | Numeric | 54,447 | 52.4% | Số tiền giao dịch. Rỗng với TRANSFER. |
| 7 | `METHOD` | String | 5 | 64.5% | Phương thức thanh toán: `ECHECK` (55,763), `COPAY` (49,888), `CASH` (49,269), `CHECK` (48,942), `CC` (48,473). |
| 8-9 | `FROMDATE`, `TODATE` | TIMESTAMP | 100K/134K | 0% | Khoảng thời gian dịch vụ. |
| 10 | `PLACEOFSERVICE` | UUID | 1,122 | 0% | Nơi thực hiện dịch vụ. |
| 11 | `PROCEDURECODE` | String | 410 | 0% | Mã thủ thuật (HCPCS/CPT). Có thể là SNOMED hoặc RxNorm (!) |
| 12-13 | `MODIFIER1`, `MODIFIER2` | String | 0 | **100%** | **Luôn rỗng.** |
| 14-17 | `DIAGNOSISREF1..4` | Integer | 1 | 0%→98.3% | **Con trỏ đến DIAGNOSIS1..8 trong claims.** DIAGNOSISREF1 luôn = 1 (trỏ đến diagnosis đầu tiên). Từ REF2 trở đi rỗng nhiều. |
| 18 | `UNITS` | Integer | 1 | 0% | **Luôn = 1.** Không có ý nghĩa phân tích. |
| 19 | `DEPARTMENTID` | Integer | 7 | 0% | Khoa/phòng. |
| 20 | `NOTES` | String | 434 | 0% | Mô tả dịch vụ (trùng với procedure/encounter/drug description). |
| 21 | `UNITAMOUNT` | Numeric | 46,712 | 69.2% | Đơn giá. Rỗng với PAYMENT. |
| 22 | `TRANSFEROUTID` | UUID | 120,091 | 83.1% | ID của TRANSFEROUT tương ứng với TRANSFERIN. |
| 23 | `TRANSFERTYPE` | String/Integer | 3 | 52.4% | Loại transfer: `1` (171K), `p` (153K), `2` (14K). |
| 24-27 | `PAYMENTS`, `ADJUSTMENTS`, `TRANSFERS`, `OUTSTANDING` | Numeric | 53K/0/27K/30K | 65%/100%/66%/31% | **Số tiền phân bổ.** ADJUSTMENTS luôn rỗng. Đây là các cột để cân đối accounting: CHARGE = PAYMENTS + ADJUSTMENTS + TRANSFERS + OUTSTANDING. |
| 28 | `APPOINTMENTID` | UUID | 61,459 | 0% | Encounter ID. |
| 29 | `LINENOTE` | String | 0 | **100%** | **Luôn rỗng.** |
| 30 | `PATIENTINSURANCEID` | UUID | 1,150 | 12.6% | ID bảo hiểm của bệnh nhân (có thể khác với PATIENTID). |
| 31 | `FEESCHEDULEID` | Integer | 1 | 0% | **Luôn = 1.** |
| 32-33 | `PROVIDERID`, `SUPERVISINGPROVIDERID` | UUID | 1,123 | 0% | Provider thực hiện và giám sát. |

#### Phân bố TYPE transaction

| TYPE | Số lượng | % | Ý nghĩa | AMOUNT có giá trị? |
|------|----------|---|---------|-------------------|
| `PAYMENT` | 252,335 | 35.5% | Bảo hiểm/bệnh nhân thanh toán | Có |
| `CHARGE` | 218,721 | 30.7% | Phí dịch vụ được tính | Có (đơn giá) |
| `TRANSFEROUT` | 120,091 | 16.9% | Chuyển tiền ra (từ 1 bên sang bên khác) | Không |
| `TRANSFERIN` | 120,091 | 16.9% | Chuyển tiền vào (nhận từ bên khác) | Không |

**Insight:** TRANSFEROUT và TRANSFERIN luôn cân bằng (120,091 mỗi loại) — đây là cơ chế chuyển tiền giữa primary payer, secondary payer và patient.

#### Luồng tài chính một claim điển hình:

```
1. CHARGE (218K) — provider tính phí dịch vụ
2. PAYMENT (252K) — insurance hoặc patient thanh toán
3. TRANSFEROUT (120K) → TRANSFERIN (120K) — điều phối giữa các bên
4. OUTSTANDING — số dư còn lại (hầu như = 0)
```

---

### 3.9. organizations.csv — Cơ Sở Y Tế

**Vai trò:** Danh mục bệnh viện, phòng khám, và cơ sở y tế.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 1,128 |
| Số cột | 11 |
| Số organization unique | 1,127 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `Id` | UUID | 1,127 | 0% | Khóa chính. |
| 2 | `NAME` | String | 984 | 0% | Tên tổ chức. Top: "STEWARD MEDICAL GROUP INC" (22 locations). |
| 3 | `ADDRESS` | String | 1,016 | 0% | Địa chỉ. |
| 4 | `CITY` | String | 319 | 0% | Thành phố. Top: BROOKLINE (36). |
| 5 | `STATE` | String | 1 | 0% | **Bang: 100% MA** (Massachusetts). |
| 6 | `ZIP` | String | 1,009 | 0% | Mã bưu điện. |
| 7 | `LAT` | Numeric | 357 | 0% | Vĩ độ. |
| 8 | `LON` | Numeric | 355 | 0% | Kinh độ. |
| 9 | `PHONE` | String | 947 | 13.6% | Số điện thoại. 13.6% rỗng. |
| 10 | `REVENUE` | Numeric | 1 | 0% | **Doanh thu: 100% = $0.0!** Synthea không mô phỏng doanh thu tổ chức — đây là cột placeholder. |
| 11 | `UTILIZATION` | Integer | 223 | 0% | **Số lượt khám** mà tổ chức đã phục vụ. Range: 1 → 2,877 (MOUNT AUBURN HOSPITAL). Đây là chỉ số quan trọng để phân tích tải. |

---

### 3.10. providers.csv — Nhà Cung Cấp Dịch Vụ Y Tế

**Vai trò:** Danh mục bác sĩ, điều dưỡng, chuyên viên y tế.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 5,057 |
| Số cột | 12 |
| Số specialty | 63 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `Id` | UUID | 5,056 | 0% | Khóa chính provider. |
| 2 | `ORGANIZATION` | UUID (FK) | 1,127 | 0% | Tổ chức mà provider trực thuộc. Top: org `6d59a1fd` có 345 providers! |
| 3 | `NAME` | String | 3,735 | 0% | Tên provider (đã làm giả). Một số tên lặp (Foster87 Abernathy524 xuất hiện 16 lần — có thể cùng tên hoặc lỗi). |
| 4 | `GENDER` | String | 2 | 0% | Giới tính: `F` (2,609; 51.6%), `M` (2,447; 48.4%). |
| 5 | `SPECIALITY` | String | **63** | 0% | **Chuyên khoa.** Top: GENERAL PRACTICE (1,128; 22.3%), PHYSICIAN ASSISTANT (542; 10.7%), NURSE PRACTITIONER (387; 7.7%). |
| 6 | `ADDRESS` | String | 1,016 | 0% | Địa chỉ nơi làm việc. Trùng với organization address. |
| 7-9 | `CITY`, `STATE`, `ZIP` | String | 319/1/1,009 | 0% | Vị trí. STATE = 100% MA. |
| 10-11 | `LAT`, `LON` | Numeric | 357/355 | 0% | Tọa độ. |
| 12 | `UTILIZATION` | Integer | 224 | 0% | **Số lượt khám provider đã phục vụ.** 3,928 providers (77.7%) có UTILIZATION = 0 — đây là providers chưa từng có encounter! |

#### Top 10 SPECIALITY

| Chuyên khoa | Số lượng | % |
|-------------|----------|---|
| GENERAL PRACTICE | 1,128 | 22.3% |
| PHYSICIAN ASSISTANT | 542 | 10.7% |
| NURSE PRACTITIONER | 387 | 7.7% |
| CLINICAL SOCIAL WORKER | 376 | 7.4% |
| PHYSICAL THERAPY | 344 | 6.8% |
| PSYCHOTHERAPY | 191 | 3.8% |
| OPHTHALMOLOGY | 166 | 3.3% |
| OPHTHALMIC TECHNICIAN | 142 | 2.8% |
| INTERNAL MEDICINE | 125 | 2.5% |
| DENTISTRY | 120 | 2.4% |

---

### 3.11. payers.csv — Đơn Vị Bảo Hiểm

**Vai trò:** Danh mục 11 công ty bảo hiểm, bao gồm cả government payers (Medicare, Medicaid) và commercial insurers.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 11 |
| Số cột | 21 |

#### Danh sách 11 payer

| # | NAME | Loại | UNIQUE_CUSTOMERS | AMOUNT_COVERED | REVENUE |
|---|------|------|------------------|----------------|---------|
| 1 | **Dual Eligible** | Government | 20 | $2.8M | $1.4M |
| 2 | **Medicare** | Government | 195 | $36.2M | $7.5M |
| 3 | **Medicaid** | Government | 416 | $119.9M | $14.1M |
| 4 | Humana | Commercial | 946 | $1.0M | $132.7M |
| 5 | Blue Cross Blue Shield | Commercial | 943 | $34.7M | $135.8M |
| 6 | UnitedHealthcare | Commercial | 950 | $1.0M | $144.1M |
| 7 | Aetna | Commercial | 954 | $1.6M | $151.9M |
| 8 | Cigna Health | Commercial | 941 | $1.3M | $154.1M |
| 9 | Anthem | Commercial | 939 | $1.3M | $159.8M |
| 10 | **NO_INSURANCE** | None | 60 | $0 | $0 |
| 11 | (unnamed) | Unknown | — | $0 | — |

**Cảnh báo nghiêm trọng:** AMOUNT_COVERED của các commercial insurers (Humana, United, Aetna, Cigna, Anthem) chỉ $1-2M — thấp hơn nhiều so với REVENUE ($130-160M). Điều này cho thấy Synthea **mô phỏng insurance không cân đối** — revenue cao nhưng coverage thấp. Medicaid lại có coverage $120M (cao nhất) — phản ánh dân số nghèo/già được Medicaid chi trả nhiều.

#### Phân tích từng cột chính

| Cột | Ý nghĩa |
|------|---------|
| `AMOUNT_COVERED` | Tổng tiền bảo hiểm đã chi trả |
| `AMOUNT_UNCOVERED` | Tổng tiền bảo hiểm từ chối chi trả |
| `REVENUE` | Doanh thu của công ty bảo hiểm |
| `COVERED_ENCOUNTERS` | Số encounter được chi trả |
| `UNCOVERED_ENCOUNTERS` | Số encounter bị từ chối |
| `COVERED/UNCOVERED_MEDICATIONS` | Số đơn thuốc được chi trả/từ chối |
| `COVERED/UNCOVERED_PROCEDURES` | Số thủ thuật được chi trả/từ chối |
| `UNIQUE_CUSTOMERS` | Số bệnh nhân duy nhất dùng bảo hiểm này |
| `QOLS_AVG` | Quality of Life Score trung bình của khách hàng |
| `MEMBER_MONTHS` | Tổng số tháng-thành-viên (member-months) |

---

### 3.12. payer_transitions.csv — Lịch Sử Bảo Hiểm

**Vai trò:** Theo dõi lịch sử thay đổi bảo hiểm của từng bệnh nhân theo thời gian.

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 53,102 |
| Số cột | 8 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa & Ghi chú |
|---|-----|------|--------|---------|-------------------|
| 1 | `PATIENT` | UUID | 1,163 | 0% | Bệnh nhân. |
| 2 | `MEMBERID` | UUID | 32,119 | 18.0% | Mã thành viên bảo hiểm. 18% rỗng. |
| 3 | `START_YEAR` | TIMESTAMP | 47,005 | 0% | Thời điểm bắt đầu giai đoạn bảo hiểm. Có giá trị từ 1913 (!). |
| 4 | `END_YEAR` | TIMESTAMP | 47,162 | 0% | Thời điểm kết thúc giai đoạn bảo hiểm. |
| 5 | `PAYER` | UUID | 10 | 0% | Payer cho giai đoạn này. |
| 6 | `SECONDARY_PAYER` | UUID | 6 | **96.3%** | Bảo hiểm phụ. Hầu hết rỗng — bệnh nhân thường chỉ có 1 bảo hiểm. |
| 7 | `OWNERSHIP` | String | 3 | 18.0% | **Quyền sở hữu bảo hiểm:** `Self` (20,558; 38.7%), `Guardian` (15,537; 29.3%), `Spouse` (7,460; 14.0%). Rỗng 18%. |
| 8 | `OWNERNAME` | String | 3,619 | 18.0% | Tên chủ sở hữu bảo hiểm (có thể khác với patient nếu là Guardian/Spouse). |

---

### 3.13. allergies.csv — Dị Ứng

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 795 |
| Số cột | 15 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `START` | DATE | 179 | 0% | Ngày phát hiện dị ứng. |
| 2 | `STOP` | — | 0 | **100%** | **Luôn rỗng** — dị ứng là vĩnh viễn. |
| 3 | `PATIENT` | UUID | 179 | 0% | Bệnh nhân. 179/1,164 (15.4%) có ít nhất 1 dị ứng. |
| 4 | `ENCOUNTER` | UUID | 179 | 0% | Encounter phát hiện dị ứng. |
| 5 | `CODE` | String (SNOMED CT) | 21 | 0% | Mã tác nhân dị ứng. |
| 6 | `SYSTEM` | String | 1 | 0% | Hệ thống mã: `Unknown` (100%). |
| 7 | `DESCRIPTION` | String | 21 | 0% | Tác nhân: Mold (102), Animal dander (100), Grass pollen (79), House dust mite (75), Tree pollen (69). |
| 8 | `TYPE` | String | 2 | 0% | `allergy` (784; 98.7%), `intolerance` (10; 1.3%). |
| 9 | `CATEGORY` | String | 3 | 0% | `environment` (492; 61.9%), `food` (234; 29.4%), `medication` (68; 8.6%). |
| 10-12 | `REACTION1`, `DESCRIPTION1`, `SEVERITY1` | String | 17/18/3 | 48.4% | Phản ứng dị ứng thứ 1. Severity: MODERATE (237), MILD (124), SEVERE (49). |
| 13-15 | `REACTION2`, `DESCRIPTION2`, `SEVERITY2` | String | 13/14/2 | 67.4% | Phản ứng dị ứng thứ 2 (ít gặp hơn). Top: Eruption of skin (53), Wheal/mề đay (50), Rhinoconjunctivitis (35). |

---

### 3.14. careplans.csv — Kế Hoạch Chăm Sóc

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 3,932 |
| Số cột | 9 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `Id` | UUID | 3,931 | 0% | Khóa chính. |
| 2 | `START` | DATE | 3,069 | 0% | Ngày bắt đầu kế hoạch. |
| 3 | `STOP` | DATE hoặc rỗng | 1,758 | 42.7% | Ngày kết thúc. 43% rỗng = kế hoạch đang tiếp diễn. |
| 4 | `PATIENT` | UUID | 1,068 | 0% | Bệnh nhân. |
| 5 | `ENCOUNTER` | UUID | 3,849 | 0% | Encounter liên quan. |
| 6 | `CODE` | String (SNOMED CT) | 37 | 0% | Mã kế hoạch. Top: Respiratory therapy (634; 16.1%), Routine antenatal care (405; 10.3%), Diabetes self management plan (364; 9.3%). |
| 7 | `DESCRIPTION` | String | 37 | 0% | Mô tả kế hoạch. |
| 8-9 | `REASONCODE`, `REASONDESCRIPTION` | String | 67 | 14.2% | Lý do cần care plan. Top: Acute bronchitis (634), Normal pregnancy (405), Prediabetes (315), Hypertension (292). |

---

### 3.15. immunizations.csv — Tiêm Chủng

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 17,010 |
| Số cột | 6 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `DATE` | TIMESTAMP | 11,618 | 0% | Ngày tiêm. |
| 2 | `PATIENT` | UUID | 1,158 | 0% | Bệnh nhân. |
| 3 | `ENCOUNTER` | UUID | 11,796 | 0% | Encounter liên quan. |
| 4 | `CODE` | String (CVX) | 21 | 0% | Mã vaccine. Top: `140` (Influenza - 9,538; 56.1%), `113` (Td - 815), `208` (COVID-19 - 725). |
| 5 | `DESCRIPTION` | String | 21 | 0% | Mô tả vaccine. |
| 6 | `BASE_COST` | Numeric | **1** | 0% | **Chi phí: 100% = $140.52.** Tất cả vaccine có cùng giá — không thực tế nhưng đơn giản cho mô phỏng. |

#### Top vaccines

| Mã CVX | Vaccine | Số mũi | % |
|---------|---------|---------|---|
| `140` | Influenza, seasonal, injectable | 9,538 | 56.1% |
| `113` | Td (adult) tetanus/diphtheria | 815 | 4.8% |
| `208` | SARS-COV-2 (COVID-19) mRNA | 725 | 4.3% |
| `20` | DTaP (bạch hầu/uốn ván/ho gà) | 604 | 3.6% |
| `133` | Pneumococcal conjugate PCV 13 | 559 | 3.3% |

---

### 3.16. devices.csv — Thiết Bị Y Tế Cấy Ghép

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 90 |
| Số cột | 7 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `START` | TIMESTAMP | 87 | 0% | Ngày cấy ghép thiết bị. |
| 2 | `STOP` | TIMESTAMP hoặc rỗng | 14 | **84.3%** | Ngày tháo/gỡ. 84% rỗng = thiết bị vĩnh viễn (pacemaker, stent...). |
| 3 | `PATIENT` | UUID | 76 | 0% | 76 bệnh nhân có thiết bị cấy ghép (6.5% dân số). |
| 4 | `ENCOUNTER` | UUID | 77 | 0% | Encounter thực hiện cấy ghép. |
| 5 | `CODE` | String (SNOMED CT) | 6 | 0% | Mã thiết bị. |
| 6 | `DESCRIPTION` | String | 6 | 0% | Tên thiết bị. Top: Implantable defibrillator (39), Coronary artery stent (20), Implantable pacemaker (16), Hemodialysis machine (10). |
| 7 | `UDI` | String | 89 | 0% | **Unique Device Identifier** — mã FDA. Mỗi thiết bị có UDI riêng, bao gồm thông tin sản xuất (ngày, lô, serial). |

---

### 3.17. imaging_studies.csv — Chẩn Đoán Hình Ảnh

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 151,638 |
| Số cột | 13 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `Id` | UUID | 920 | 0% | Khóa chính study. Chỉ có 920 giá trị unique → 1 study tạo ra ~165 instances (ảnh). |
| 2 | `DATE` | TIMESTAMP | 920 | 0% | Ngày chụp. |
| 3 | `PATIENT` | UUID | 238 | 0% | Bệnh nhân. Top patient có 27,816 imaging studies! (bệnh nhân ung thư cần CT định kỳ). |
| 4 | `ENCOUNTER` | UUID | 920 | 0% | Encounter liên quan. |
| 5 | `SERIES_UID` | String (DICOM) | 920 | 0% | DICOM Series UID. |
| 6 | `BODYSITE_CODE` | String (SNOMED CT) | 9 | 0% | Vị trí giải phẫu. Top: `51185008` (Thoracic structure - 151,211; 99.7%). |
| 7 | `BODYSITE_DESCRIPTION` | String | 10 | 0% | Mô tả vị trí. |
| 8 | `MODALITY_CODE` | String (DICOM) | 4 | 0% | Phương thức chụp: `CT` (151,094; 99.6%), `US` (225), `DX` (214), `CR` (104). |
| 9 | `MODALITY_DESCRIPTION` | String | 4 | 0% | Mô tả: Computed Tomography, Ultrasound, Digital Radiography, Computed Radiography. |
| 10 | `INSTANCE_UID` | String (DICOM) | 151,414 | 0% | DICOM Instance UID. Mỗi ảnh có UID riêng. |
| 11 | `SOP_CODE` | String (DICOM) | 4 | 0% | DICOM SOP Class. |
| 12 | `SOP_DESCRIPTION` | String | 5 | 0% | Mô tả SOP. |
| 13 | `PROCEDURE_CODE` | String (SNOMED CT) | 10 | 0% | Mã thủ thuật liên quan. Top: `16335031000119103` (CT chest without contrast - 151,094). |

**Insight:** Imaging studies gần như độc quyền là CT ngực (99.6%) — phản ánh mô hình bệnh ung thư phổi trong Synthea tạo ra rất nhiều CT follow-up. 238 bệnh nhân có imaging (20.4%), nhưng chỉ 4-5 bệnh nhân chiếm phần lớn studies.

---

### 3.18. supplies.csv — Vật Tư Y Tế

| Thuộc tính | Giá trị |
|------------|--------|
| Số dòng | 1,574 |
| Số cột | 6 |

#### Phân tích từng cột

| # | Cột | Kiểu | Unique | % Empty | Ý nghĩa |
|---|-----|------|--------|---------|---------|
| 1 | `DATE` | DATE | 158 | 0% | Ngày sử dụng vật tư. |
| 2 | `PATIENT` | UUID | 20 | 0% | **Chỉ 20 bệnh nhân** có supplies — tập trung vào bệnh nhân COVID-19 nặng hoặc ICU. |
| 3 | `ENCOUNTER` | UUID | 25 | 0% | Encounter liên quan. |
| 4 | `CODE` | String (SNOMED CT) | 20 | 0% | Mã vật tư. |
| 5 | `DESCRIPTION` | String | 20 | 0% | Mô tả. Top: Disposable respirator (254), Nitrile glove (254), Isolation gown (254), Alcohol disinfectant (254). |
| 6 | `QUANTITY` | Integer | 9 | 0% | Số lượng. Top: 2 (558), 1 (253), 8 (229), 24 (227), 12 (227). |

**Insight:** Supplies chỉ xuất hiện ở 20 bệnh nhân (1.7%), tập trung vào các encounter đặc biệt (ICU, COVID-19). Đây là dữ liệu bổ trợ, ít có ý nghĩa phân tích tổng quát.

---

## 4. Sơ Đồ Quan Hệ Toàn Diện

```
                          ┌──────────────────┐
                          │    patients       │
                          │    (1,164)        │
                          └──┬───┬───┬───┬───┘
                             │   │   │   │
         ┌───────────────────┘   │   │   └───────────────────┐
         │                       │   │                       │
         ▼                       │   │                       ▼
┌─────────────────┐              │   │          ┌─────────────────────┐
│   encounters    │──────────────┘   │          │  payer_transitions  │
│   (61,460)      │                  │          │  (53,102)           │
└──┬──┬──┬──┬──┬──┘                  │          └─────────────────────┘
   │  │  │  │  │  │                  │
   │  │  │  │  │  │    ┌─────────────┘
   │  │  │  │  │  │    │
   ▼  ▼  ▼  ▼  ▼  ▼    ▼
┌──────┐┌──────┐┌──────┐┌──────┐┌──────┐┌──────┐
│condi-││medi- ││obser-││proce-││immuni││aller-│
│tions ││cation││vation││dures ││zation││gies  │
│38K   ││56K   ││531K  ││84K   ││17K   ││795   │
└──────┘└──────┘└──────┘└──────┘└──────┘└──────┘

┌──────────────┐  ┌──────────┐
│organizations │  │providers │
│(1,128)       │  │(5,057)   │
│              │  │          │
│ 1───< providers │          │
└──────────────┘  └──────────┘

┌──────────────────────────────────────────────────┐
│                 TÀI CHÍNH                         │
│  payers (11) ──< claims (118K)                     │
│                    │                               │
│                    └──< claims_transactions (711K) │
│  payer_transitions (53K) → patient insurance history│
└──────────────────────────────────────────────────┘
```

### Tổng kết các FK chính (dùng UUID)

| Bảng con | FK | Tham chiếu |
|----------|-----|-----------|
| encounters | `PATIENT` | patients.Id |
| encounters | `ORGANIZATION` | organizations.Id |
| encounters | `PROVIDER` | providers.Id |
| encounters | `PAYER` | payers.Id |
| conditions | `PATIENT` | patients.Id |
| conditions | `ENCOUNTER` | encounters.Id |
| medications | `PATIENT` | patients.Id |
| medications | `ENCOUNTER` | encounters.Id |
| medications | `PAYER` | payers.Id |
| observations | `PATIENT` | patients.Id |
| observations | `ENCOUNTER` | encounters.Id (93.9% có) |
| procedures | `PATIENT` | patients.Id |
| procedures | `ENCOUNTER` | encounters.Id |
| claims | `PATIENTID` | patients.Id |
| claims | `PROVIDERID` | providers.Id |
| claims | `APPOINTMENTID` | encounters.Id |
| claims_transactions | `CLAIMID` | claims.Id |
| claims_transactions | `PATIENTID` | patients.Id |
| payer_transitions | `PATIENT` | patients.Id |
| payer_transitions | `PAYER` | payers.Id |
| immunizations | `PATIENT` | patients.Id |
| immunizations | `ENCOUNTER` | encounters.Id |
| allergies | `PATIENT` | patients.Id |
| allergies | `ENCOUNTER` | encounters.Id |
| careplans | `PATIENT` | patients.Id |
| careplans | `ENCOUNTER` | encounters.Id |
| devices | `PATIENT` | patients.Id |
| devices | `ENCOUNTER` | encounters.Id |
| imaging_studies | `PATIENT` | patients.Id |
| imaging_studies | `ENCOUNTER` | encounters.Id |
| supplies | `PATIENT` | patients.Id |
| supplies | `ENCOUNTER` | encounters.Id |

---

## 5. Hệ Thống Mã Hóa Y Tế

| Hệ thống mã | Sử dụng cho bảng | Số mã unique | Mô tả |
|-------------|-----------------|-------------|-------|
| **SNOMED CT** | conditions (202), procedures (170), careplans (37), allergies (21), devices (6), imaging_studies (BODYSITE/PROCEDURE) | ~432 | Mã hóa lâm sàng toàn diện — chẩn đoán, thủ thuật, giải phẫu |
| **LOINC** | observations (234) | 234 | Mã hóa xét nghiệm, vital signs, surveys |
| **RxNorm** | medications (170) | 170 | Mã hóa dược phẩm |
| **CVX** | immunizations (21) | 21 | Mã hóa vắc-xin |
| **ICD-10-CM** | claims (DIAGNOSIS1..8) | ~176 | Mã chẩn đoán cho bảo hiểm (có thể overlap với SNOMED) |
| **HCPCS/CPT** | claims_transactions (PROCEDURECODE) | ~410 | Mã thủ thuật cho billing |
| **DICOM** | imaging_studies (SERIES_UID, INSTANCE_UID, SOP_CODE) | 920/151K/4 | Chuẩn ảnh y tế — series, instance, SOP class |
| **UDI** | devices (89) | 89 | FDA Unique Device Identifier |
| **UUID v4** | Tất cả các bảng (Id, FK) | ~1.1M | Định danh toàn cục |

---

## 6. Đặc Điểm Kỹ Thuật Cho Data Engineer

### 6.1. Kiểu dữ liệu & Chất lượng
- **ID**: UUID v4 (đảm bảo tính duy nhất, thuận tiện cho distributed systems)
- **Ngày tháng**: ISO 8601 (có timestamp đầy đủ hoặc chỉ date), cột STOP thường NULL
- **Số tiền**: Decimal (USD), cần rounding/precision khi ETL
- **Empty strings**: Rất phổ biến. Luôn phải xử lý `WHERE col != ''` trước khi cast

### 6.2. Các vấn đề chất lượng dữ liệu cần chú ý

| Vấn đề | Mức độ | Xử lý đề xuất |
|--------|--------|---------------|
| 70% PAYER_COVERAGE = $0 ở encounters | **Nghiêm trọng** | Cần validation, có thể là lỗi Synthea |
| 87% PAYER_COVERAGE = $0 ở medications | **Nghiêm trọng** | Cần validation |
| MARITAL 72% rỗng | Trung bình | Chấp nhận NULL, không dùng làm dimension chính |
| ZIP 47% rỗng ở patients | Trung bình | Dùng LAT/LON thay thế |
| ZIP 100% rỗng ở observations ENCOUNTER (6%) | Thấp | Exclude khi cần FK chính xác |
| RACE có giá trị không chuẩn (M, S) | Trung bình | Map sang race chuẩn hoặc để nguyên |
| OUTSTANDING luôn = 0 ở claims | **Nghiêm trọng** | Không dùng để phân tích nợ |
| ADJUSTMENTS luôn rỗng ở claims_transactions | Trung bình | Bỏ qua cột này |
| ~50% conditions là social findings, không phải bệnh | **Nghiêm trọng** | Cần phân loại disorder vs finding |

### 6.3. Mô hình dữ liệu
- **Star Schema** với `fact_encounter` là fact table trung tâm
- **Billing star** riêng với `fact_claim` và `fact_claim_transaction`
- **UUID** làm natural key xuyên suốt — dễ join, không cần mapping
- **Không có FK constraint** trong CSV → cần tự enforce trong database

### 6.4. Gợi ý pipeline xử lý

```
CSV → raw_synthea (TEXT) → stg_synthea (typed VIEWS) → mart_healthcare (star schema)
```

### 6.5. Các use case phân tích điển hình

| Use case | Bảng chính | Metric |
|----------|-----------|--------|
| **Phân tích dân số** | patients | Phân bố tuổi, giới tính, chủng tộc, địa lý |
| **Chi phí y tế** | encounters, medications | TOTAL_CLAIM_COST, PAYER_COVERAGE, out-of-pocket |
| **Gánh nặng bệnh tật** | conditions | Số condition/patient, chronic rate, active rate |
| **Utilization** | encounters, providers, organizations | Encounter count, duration, provider workload |
| **Dược phẩm** | medications | Top drugs, cost, dispenses, adherence |
| **Bảo hiểm** | claims, payer_transitions | Coverage rate, payer market share, transitions |
| **Screening** | observations, procedures | Lab coverage rate, depression screening rate |

---

## 7. Hạn Chế & Lưu Ý

1. **Dữ liệu synthetic**: Không phản ánh dân số thực. Không dùng cho clinical research.
2. **Giới hạn địa lý**: 100% Massachusetts (MA). Không có tính đại diện quốc gia.
3. **Coverage rate bất thường**: ~70% encounters và ~87% medications có PAYER_COVERAGE = $0 — không thực tế với hệ thống y tế Mỹ.
4. **OUTSTANDING luôn = 0**: Không mô phỏng nợ xấu y tế.
5. **Mô hình bệnh hạn chế**: ~130 modules bệnh, tập trung vào top 10 conditions (tim mạch, tiểu đường, hô hấp).
6. **Thiếu real-time data**: Không có wearable, IoT, streaming.
7. **Claims transactions phức tạp**: 33 cột, nhiều cột rỗng — cần chọn lọc kỹ cột nào dùng.
8. **Conditions lẫn social history**: ~50% là social findings — cần phân loại cẩn thận.
9. **Không có FHIR**: Dữ liệu ở dạng CSV phẳng, không theo chuẩn FHIR/HL7.
10. **Không có genomics/biomarker**: Không có dữ liệu gen, protein, hay marker phân tử.

---

*Ngày phân tích: 2026-08-09 | Công cụ sinh dữ liệu: Synthea v3.x | Tổng số bản ghi: ~1.8M | Trạng thái: Đã phân tích toàn bộ 18 bảng với phân tích từng cột*
