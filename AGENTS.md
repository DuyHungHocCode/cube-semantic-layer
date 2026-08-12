# AGENTS.md — Blueprint, Conventions & Domain Knowledge

## Project: synthea-cube-analytics

Nền tảng dữ liệu y tế: CSV → PostgreSQL → Cube Core semantic layer → sẵn sàng LLM text-to-SQL.

---

## 0. Agent Rules

| Rule | Detail |
|------|--------|
| **Lệnh thực tế** | Chỉ đưa ra lệnh để user tự chạy bằng tay. Không tự ý thực thi các lệnh quan trọng như `docker compose up`, `psql`, `python ingestion/main.py`. Chỉ tự động chạy các lệnh an toàn như `ls`, `cat`, `mkdir`, phân tích dữ liệu. |
| **Kiểm tra trước khi chạy** | Luôn hỏi user trước khi thực hiện lệnh có thay đổi hệ thống (ghi file SQL quan trọng thì được phép). |
| **Giải thích lệnh** | Khi đưa ra lệnh, giải thích ngắn gọn lệnh đó làm gì. |
| **TIẾNG VIỆT ƯU TIÊN** | Toàn bộ dự án hướng đến khách hàng Việt Nam. Mọi tên bảng, tên cột, comment trong database ở tầng mart/phân tích PHẢI dùng tiếng Việt (có thể viết tắt). Các từ chuyên ngành/kỹ thuật (UUID, PK, FK, SNOMED CT, LOINC, RxNorm, code, type, status...) được giữ nguyên tiếng Anh. File code, biến Python/JS vẫn dùng tiếng Anh. Tầng raw (source) và staging (stg) giữ nguyên tên CSV gốc cho cột nguồn. |

---

## 1. Project Identity

| Thuộc tính | Giá trị |
|------------|---------|
| **Tên dự án** | `synthea-cube-analytics` |
| **Mục tiêu giai đoạn hiện tại** | Xây nền tảng dữ liệu (raw → staging → mart → semantic layer), chưa tích hợp LLM |
| **Tech stack** | PostgreSQL 16, Python 3.11+, Cube Core, Docker Compose |
| **Dataset** | Synthea Synthetic Patient Data (~1.8M rows, 18 CSV files, 1,164 patients) |
| **Ngôn ngữ code** | SQL (transformation), Python (ingestion), JavaScript (Cube model) |
| **OS** | Linux |

### What we ARE building now
- SQL warehouse pipeline: raw → staging → mart
- Cube Core semantic layer with measures, dimensions, joins, views
- Metadata catalog (business glossary, metrics, questions) — phục vụ LLM sau này

### What we ARE NOT building now
- LLM integration / chatbot / text-to-SQL engine
- Frontend / BI dashboard
- Custom API backend (Cube already provides REST + GraphQL)
- Kubernetes, Airflow, dbt, CI/CD, monitoring

---

## 2. Synthea Domain Knowledge

### Dataset overview
Synthea mô phỏng hồ sơ y tế của bệnh nhân tại Massachusetts (USA). Dữ liệu **synthetic**, không phải dữ liệu thật.

### File inventory (18 CSV)

| File | Rows | Domain | Key fields |
|------|------|--------|------------|
| `patients.csv` | 1,164 | Core entity | Id (UUID), BIRTHDATE, DEATHDATE, GENDER, RACE, ETHNICITY, MARITAL, CITY, STATE, ZIP, LAT, LON, HEALTHCARE_EXPENSES, HEALTHCARE_COVERAGE |
| `encounters.csv` | 61,460 | Events (fact) | Id (UUID), PATIENT, ORGANIZATION, PROVIDER, PAYER, ENCOUNTERCLASS, START, STOP, TOTAL_CLAIM_COST, PAYER_COVERAGE |
| `conditions.csv` | 38,095 | Diagnoses | START, STOP, PATIENT, ENCOUNTER, CODE (SNOMED CT), DESCRIPTION |
| `medications.csv` | 56,431 | Prescriptions | START, STOP, PATIENT, PAYER, ENCOUNTER, CODE (RxNorm), DESCRIPTION, BASE_COST, DISPENSES, TOTALCOST |
| `observations.csv` | 531,145 | Lab/vital signs | DATE, PATIENT, ENCOUNTER, CATEGORY, CODE (LOINC), DESCRIPTION, VALUE, UNITS, TYPE |
| `procedures.csv` | 83,824 | Procedures | START, STOP, PATIENT, ENCOUNTER, CODE (SNOMED CT), DESCRIPTION, BASE_COST |
| `claims.csv` | 117,890 | Insurance claims | Id (UUID), PATIENTID, PROVIDERID, PRIMARYPATIENTINSURANCEID, DIAGNOSIS1..8, SERVICEDATE, STATUS1/2/P, OUTSTANDING1/2/P |
| `claims_transactions.csv` | 711,239 | Claim line items | ID, CLAIMID, PATIENTID, TYPE (CHARGE/PAYMENT/ADJUSTMENT), AMOUNT, METHOD |
| `organizations.csv` | 1,128 | Hospitals/facilities | Id (UUID), NAME, CITY, STATE, ZIP, LAT, LON, REVENUE, UTILIZATION |
| `providers.csv` | 5,057 | Doctors/staff | Id (UUID), ORGANIZATION (FK), NAME, GENDER, SPECIALITY, UTILIZATION |
| `payers.csv` | 11 | Insurance payers | Id (UUID), NAME, AMOUNT_COVERED, REVENUE, UNIQUE_CUSTOMERS, MEMBER_MONTHS |
| `payer_transitions.csv` | 53,102 | Insurance history | PATIENT, PAYER, START_YEAR, END_YEAR, OWNERSHIP |
| `allergies.csv` | 795 | Allergies | PATIENT, ENCOUNTER, CODE (SNOMED), DESCRIPTION, TYPE, CATEGORY, REACTION, SEVERITY |
| `careplans.csv` | 3,932 | Care plans | PATIENT, ENCOUNTER, CODE (SNOMED), DESCRIPTION, REASONCODE |
| `immunizations.csv` | 17,010 | Vaccines | PATIENT, ENCOUNTER, CODE (CVX), DESCRIPTION, BASE_COST |
| `devices.csv` | 90 | Implanted devices | PATIENT, ENCOUNTER, CODE (SNOMED), DESCRIPTION, UDI |
| `imaging_studies.csv` | 151,638 | Radiology | PATIENT, ENCOUNTER, BODYSITE_CODE, MODALITY_CODE, SERIES_UID, SOP_CODE |
| `supplies.csv` | 1,574 | Medical supplies | PATIENT, ENCOUNTER, CODE (SNOMED), DESCRIPTION, QUANTITY |

### Medical coding systems used

| System | Used in | Example |
|--------|---------|---------|
| **SNOMED CT** | Conditions, Procedures, Allergies, Careplans, Devices, Supplies | `10509002` = Acute bronchitis |
| **LOINC** | Observations | `8302-2` = Body Height |
| **RxNorm** | Medications | `1014676` = cetirizine HCl 5 MG |
| **CVX** | Immunizations | `08` = Hep B |
| **ICD-10-CM** | Claims (DIAGNOSIS1..8) | Billing diagnosis codes |
| **DICOM** | Imaging Studies | SOP Instance UID, Series UID |
| **UDI** | Devices | FDA Unique Device Identifier |

### Encounter classes

| Class | Mô tả tiếng Việt | Business meaning |
|-------|-------------------|------------------|
| `wellness` | Khám sức khỏe định kỳ | Preventive care, annual checkup |
| `ambulatory` | Khám ngoại trú thông thường | Routine outpatient visit |
| `emergency` | Cấp cứu | ER visit |
| `inpatient` | Nội trú | Hospital admission |
| `outpatient` | Ngoại trú chuyên khoa | Specialist outpatient |
| `urgentcare` | Khám khẩn cấp | Urgent care center |
| `home` | Chăm sóc tại nhà | Home health visit |
| `virtual` | Khám từ xa | Telehealth/telemedicine |

### Key business terms

| Term | Definition |
|------|------------|
| **Patient** | Cá nhân có hồ sơ y tế, định danh bởi UUID |
| **Encounter** | 1 lần tương tác giữa patient và hệ thống y tế |
| **Condition** | 1 chẩn đoán/tình trạng bệnh, có START/STOP, mã SNOMED CT |
| **Active condition** | Condition có STOP IS NULL (đang mắc bệnh) |
| **Chronic condition** | Condition kéo dài > 365 ngày |
| **Medication** | Thuốc được kê đơn, mã RxNorm, có DISPENSES (số lần cấp) |
| **Observation** | Kết quả xét nghiệm/chỉ số, mã LOINC, có VALUE và UNITS |
| **Procedure** | Thủ thuật y tế, mã SNOMED CT |
| **Claim** | Yêu cầu thanh toán bảo hiểm, có primary/secondary |
| **Claim Transaction** | Giao dịch chi tiết trong claim (CHARGE, PAYMENT, ADJUSTMENT) |
| **Payer** | Đơn vị bảo hiểm (Medicare, Medicaid, tư nhân) |
| **Payer Coverage** | Số tiền bảo hiểm chi trả |
| **Patient Out-of-Pocket** | Số tiền bệnh nhân tự trả = Total Claim Cost - Payer Coverage |
| **Coverage Rate** | Tỷ lệ bảo hiểm chi trả = Payer Coverage / Total Claim Cost × 100% |
| **Readmission** | Bệnh nhân quay lại khám trong 30 ngày sau khi xuất viện |

---

## 3. Project Structure

```
synthea-cube-analytics/
├── AGENTS.md                         # ← THIS FILE: domain knowledge + conventions
├── README.md                         # Project overview, setup, commands
├── Makefile                          # Task runner
├── docker-compose.yml                # PostgreSQL + Cube + Adminer
├── .env.example                      # Template env vars (COMMIT)
├── .env                              # Actual secrets (GITIGNORE)
├── .gitignore
│
├── data/
│   ├── raw/synthea/*.csv             # Source CSV files (GITIGNORE)
│   └── sample/*.csv                  # Small sample CSVs for CI/tests (COMMIT)
│
├── db/                               # Database DDL scripts, organized by schema
│   ├── 00_init_schemas.sql           # CREATE SCHEMA + extensions
│   ├── source/
│   │   ├── 01_create_source_tables.sql   # 18 tables mirror CSV (all TEXT)
│   │   └── 02_load_source_data.sql       # COPY CSV → source tables
│   ├── stg/
│   │   └── 03_create_stg_tables.sql      # Staging tables (typed, snake_case, 29 tables)
│   └── product/
│       ├── 04_create_dim_tables.sql      # Dimension tables (dim_benh_nhan, dim_ngay...)
│       └── 05_create_fact_tables.sql     # Fact tables (fact_luot_kham, fact_yeu_cau...)
│
├── ingestion/                        # Python: CSV → raw_synthea
│   ├── main.py                       # Entry point
│   ├── config.py                     # ENV-based config
│   ├── db.py                         # PostgreSQL connection
│   ├── file_scanner.py               # Scan CSV dir, validate presence
│   ├── validator.py                  # Header/column/type validation
│   ├── loader.py                     # Bulk COPY into raw tables
│   └── logging_config.py             # Structured logging
│
├── cube/                             # Cube Core project
│   ├── cube.js                       # Cube config
│   ├── package.json
│   ├── .env.example
│   └── model/
│       ├── cubes/                    # 1 file per business entity
│       ├── views/                    # Business-friendly views
│       ├── pre_aggregations/         # Performance rollups
│       └── security/                 # Context/tenant (future)
│
├── metadata/                         # Semantic metadata for LLM
│   ├── business_glossary.yml
│   ├── metric_catalog.yml
│   ├── dimension_catalog.yml
│   ├── table_catalog.yml
│   ├── column_descriptions.yml
│   └── question_examples.yml
│
├── docs/                             # Architecture docs
│   ├── architecture.md
│   ├── database_design.md
│   ├── ingestion_guide.md
│   ├── transformation_guide.md
│   ├── cube_setup.md
│   ├── semantic_layer.md
│   ├── quality_checks.md
│   └── metadata_for_llm.md
│
├── notebooks/                        # Jupyter EDA (optional)
├── tests/                            # Unit/integration tests
│   ├── test_ingestion.py
│   ├── test_quality.py
│   ├── test_cube_queries.py
│   └── fixtures/sample_data/
└── scripts/                          # Shell utilities
    ├── setup_db.sh
    ├── download_synthea.sh
    ├── run_pipeline.sh
    └── reset_db.sh
```

---

## 4. Naming Conventions

### General principles
- **`snake_case`** for ALL names that touch the database (schemas, tables, columns, views)
- **`PascalCase`** ONLY in raw layer (to mirror CSV source exactly as-is)
- **`camelCase`** for JavaScript/Cube files (Cube convention)
- **`kebab-case`** for file names that are not code modules
- **Tiếng Việt** cho mọi tên bảng, tên cột, comment trong database; **English** cho biến Python/JS
- **Từ chuyên ngành/kỹ thuật** (SNOMED CT, LOINC, RxNorm, UUID, code, type...) được giữ nguyên tiếng Anh

### SQL: Schema & table naming (schema tiếng Anh, bảng tiếng Việt)

| Tầng | Schema | Tên bảng (mẫu) | Quy tắc đặt tên |
|------|--------|----------------|-----------------|
| Raw | `source` | `source.patients` | Tên bảng = tên file CSV (giữ nguyên), giữ nguyên tên cột nguồn |
| Staging | `stg` | `stg.nt_benh_nhan` | Prefix nhóm (`dm_`, `nt_`, `ls_`, `bh_`, `tt_`, `ha_`), cột snake_case tiếng Việt, cast kiểu |
| Catalog/Danh mục | `stg` | `stg.dm_code_system` | Prefix `dm_` (danh mục), tên bảng tiếng Việt |
| Core/Nền tảng | `stg` | `stg.nt_benh_nhan` | Prefix `nt_` (nền tảng), tên bảng tiếng Việt |
| Clinical/Lâm sàng | `stg` | `stg.ls_chan_doan` | Prefix `ls_` (lâm sàng), tên bảng tiếng Việt |
| Insurance/Bảo hiểm | `stg` | `stg.bh_giai_doan` | Prefix `bh_` (bảo hiểm), tên bảng tiếng Việt |
| Billing/Thanh toán | `stg` | `stg.tt_yeu_cau` | Prefix `tt_` (thanh toán), tên bảng tiếng Việt |
| Imaging/Hình ảnh | `stg` | `stg.ha_phien_chup` | Prefix `ha_` (hình ảnh), tên bảng tiếng Việt |
| Product/Phân tích | `product` | `product.dim_benh_nhan` | Prefix `dim_` / `fact_`, tên bảng tiếng Việt |

### SQL: Column naming (tiếng Việt, có thể viết tắt)

```sql
-- ✅ TỐT
benh_nhan_id, ngay_bat_dau_kham, tong_chi_phi_claim, co_tu_vong, nhom_tuoi

-- ❌ TRÁNH
patient_id, encounter_start_date, total_claim_cost, is_deceased, age_group
```

### Column naming patterns (tiếng Việt)

| Pattern | Ý nghĩa | Ví dụ |
|---------|---------|-------|
| `*_id` | Khóa ngoại (UUID) | `benh_nhan_id`, `luot_kham_id` |
| `*_sk` | Surrogate key (BIGSERIAL) | `bn_sk`, `cd_sk` |
| `ngay_*` | Ngày (không giờ) | `ngay_sinh`, `ngay_kham` |
| `thoi_diem_*` | Timestamp có timezone | `thoi_diem_bat_dau`, `thoi_diem_ket_thuc` |
| `co_*` / `la_*` | Boolean flag | `co_tu_vong`, `la_man_tinh`, `la_hoat_dong` |
| `so_*` | Số lượng | `so_luot_kham`, `so_benh_nhan` |
| `tien_*` | Số tiền | `tien_thanh_toan`, `tien_bao_hiem` |
| `ty_le_*` | Tỷ lệ/Phần trăm | `ty_le_bao_phu`, `ty_le_tai_nhap_vien` |
| `chi_phi_*` | Chi phí (USD) | `chi_phi_co_ban`, `tong_chi_phi_thuoc` |
| `ma_*` | Mã code | `ma_chan_doan`, `ma_thuoc` |
| `ten_*` | Tên hiển thị | `ten_benh_nhan`, `ten_thuoc`, `ten_to_chuc` |
| `thoi_gian_*` | Khoảng thời gian | `thoi_gian_kham_phut`, `thoi_gian_benh_ngay` |
| `mo_ta_*` | Mô tả | `mo_ta_chan_doan`, `mo_ta_thuoc` |

### Python: Module & function naming

```python
# ✅ GOOD
def load_csv_to_raw():
def validate_headers():
def calculate_age(birthdate):

# ❌ AVOID
def loadCsvToRaw():
def ValidateHeaders():
```

### Cube: File & identifier naming

```javascript
// File name: Patients.js (PascalCase)
// Cube name: Patients
// Measure: patientCount, totalClaimCost (camelCase)
// Dimension: patientId, encounterClass, ageGroup (camelCase)
// View name: PatientOverview (PascalCase)
```

### Metadata YAML: Key naming

```yaml
# ✅ GOOD
display_name: "Số bệnh nhân"
common_questions:
  - "Có bao nhiêu bệnh nhân?"

# Snake_case for YAML keys
allowed_dimensions: ["gender", "age_group"]
```

---

## 5. Conventions

### Git

| Rule | Detail |
|------|--------|
| **Branch** | `main` (production-ready), feature branches: `phase/X-description` |
| **Commit message** | Conventional commits: `feat:`, `fix:`, `docs:`, `refactor:`, `test:` |
| **No commit** | `data/raw/synthea/*.csv`, `.env`, `cube/node_modules/`, `__pycache__/` |
| **Must commit** | All `.sql`, `.py`, `.js`, `.yml`, `.md` source files |

### Database

| Rule | Detail |
|------|--------|
| **Raw layer** | All columns as TEXT. Add `_loaded_at TIMESTAMP DEFAULT NOW()`. Never modify source data. |
| **Staging layer** | Use VIEWs (not MATERIALIZED VIEWs in MVP). Cast: UUID, DATE, TIMESTAMPTZ, NUMERIC, INTEGER, BOOLEAN. |
| **Mart layer** | Use TABLEs. FK references use natural keys (UUID). Add surrogate keys (BIGSERIAL) on dimensions only. |
| **NULL handling** | Empty string in raw → NULL in staging. Use COALESCE() or CASE WHEN col = '' THEN NULL. |
| **Date casting** | `col::DATE` with validation: `WHERE col IS NOT NULL AND col != ''`. |

### Cube Model

| Rule | Detail |
|------|--------|
| **Table reference** | All cubes point to `mart_healthcare.*` tables |
| **PK** | Always expose the primary key as a `string` dimension with `primaryKey: true` |
| **Joins** | Use `belongsTo` / `hasMany` relationships. Always define `relationship` field. |
| **Descriptions** | EVERY measure and dimension MUST have a `description`. EVERY cube MUST have `description`. |
| **Metadata** | Add `meta.ai_context` and `meta.common_questions` to each measure for future LLM integration. |
| **Views** | Group 4-8 related measures + dimensions per view. Hide technical IDs. Use business-friendly names. |

### Time handling

| Rule | Detail |
|------|--------|
| **Time zones** | All timestamps stored as TIMESTAMPTZ (UTC). Cube auto-converts to user timezone. |
| **Date dimension** | Always use `dim_date` for date-level reporting. Join on `*_date_sk` (integer YYYYMMDD). |
| **Granularity** | Cube time dimensions: `day`, `week`, `month`, `quarter`, `year`. |

---

## 6. Database Design

### Architecture: 3 schemas (source → stg → product)

```
CSV files
  │
  ▼
┌─────────────────────────────────────────────┐
│ source (18 tables)                           │
│ • TEXT columns, mirror CSV                   │
│ • + _loaded_at, + _source_file               │
│ • Zero business logic                        │
└─────────────────────────────────────────────┘
  │
  ▼
┌─────────────────────────────────────────────┐
│ stg (29 tables — 6 nhóm nghiệp vụ)          │
│ • snake_case column names (tiếng Việt)       │
│ • Cast types: UUID, DATE, NUMERIC, TIMESTAMP │
│ • Computed: tuoi, nhom_tuoi, co_tu_vong,     │
│   thoi_gian_kham, trang_thai_benh,           │
│   tien_tu_tra, ty_le_bao_phu                 │
│ • FK normalization                           │
│                                              │
│   dm_* — Danh mục (8 bảng):                  │
│   dm_code_system, dm_concept,               │
│   dm_concept_domain, dm_to_chuc,            │
│   dm_nhan_vien, dm_bao_hiem,                │
│   dm_khoa, dm_loai_claim                    │
│                                              │
│   nt_* — Nền tảng (2 bảng):                  │
│   nt_benh_nhan, nt_luot_kham                │
│                                              │
│   ls_* — Lâm sàng (10 bảng):                 │
│   ls_chan_doan, ls_don_thuoc, ls_xet_nghiem │
│   ls_thu_thuat, ls_di_ung, ls_phan_ung      │
│   ls_ke_hoach_cs, ls_tiem_chung              │
│   ls_thiet_bi_cay, ls_vat_tu                │
│                                              │
│   bh_* — Bảo hiểm (2 bảng):                  │
│   bh_giai_doan, bh_don_vi_chi_tra           │
│                                              │
│   tt_* — Thanh toán (5 bảng):                │
│   tt_yeu_cau, tt_trach_nhiem,               │
│   tt_chan_doan, tt_giao_dich,               │
│   tt_gdich_chan_doan                         │
│                                              │
│   ha_* — Hình ảnh (2 bảng):                  │
│   ha_phien_chup, ha_anh                     │
└─────────────────────────────────────────────┘
  │
  ▼
┌─────────────────────────────────────────────┐
│ product (star schema — triển khai sau)       │
│ • dim_benh_nhan, dim_nhan_vien, dim_to_chuc │
│ • dim_bao_hiem, dim_chan_doan, dim_don_thuoc│
│ • dim_thu_thuat, dim_loai_xet_nghiem         │
│ • dim_ngay (YYYYMMDD surrogate)              │
│ • fact_luot_kham, fact_chan_doan             │
│ • fact_don_thuoc, fact_xet_nghiem            │
│ • fact_thu_thuat, fact_yeu_cau               │
│ • fact_giao_dich                             │
└─────────────────────────────────────────────┘
```

### MVP: 5 bảng lõi

For MVP, focus on these 5 core entities:

```
source: patients, encounters, conditions, medications, claims

stg: nt_benh_nhan, nt_luot_kham, ls_chan_doan,
     ls_don_thuoc (với dm_bao_hiem, dm_concept, dm_code_system)

product (sau):
  dim_benh_nhan, dim_bao_hiem, dim_chan_doan, dim_don_thuoc, dim_ngay
  fact_luot_kham, fact_chan_doan, fact_don_thuoc, fact_yeu_cau
```

---

## 7. Cube Semantic Layer

### Cube → mart table mapping

| Cube | Source Table | Key Measures | Key Dimensions |
|------|-------------|--------------|----------------|
| `Patients` | `product.dim_benh_nhan` | soBenhNhan, soTuVong, tuoiTrungBinh, tongChiPhiYTe | gioiTinh, chungToc, danToc, nhomTuoi, tinhTrangHonNhan, thanhPho, bang, coTuVong |
| `Encounters` | `product.fact_luot_kham` | soLuotKham, soBenhNhanDuyNhat, tongChiPhiClaim, tongTienBaoHiem, tongTienTuTra, chiPhiKhamTrungBinh, tgKhamTrungBinhPhut, soLuotCapCuu, soLuotNoiTru, tyLeBaoPhu | loaiKham, moTaKham, ngayBatDauKham |
| `Conditions` | `product.fact_chan_doan` | soLuotChanDoan, soBenhNhanChanDoan, soChanDoanHoatDong, soBenhNhanManTinh, tgBenhTrungBinhNgay | maChanDoan, tenChanDoan, phanLoaiChanDoan, trangThaiBenh, laHoatDong, laManTinh |
| `Medications` | `product.fact_don_thuoc` | soDonThuoc, soBenhNhanDungThuoc, tongChiPhiThuoc, chiPhiThuocTrungBinh, tongSoLanCap | maThuoc, tenThuoc, nhomThuoc |
| `Observations` | `product.fact_xet_nghiem` | soLuotXn, soBenhNhanXn, giaTriTrungBinh, giaTriNhoNhat, giaTriLonNhat | maXn, tenXn, nhomXn, giaTriSo, donVi |
| `Procedures` | `product.fact_thu_thuat` | soThuThuat, soBenhNhanThuThuat, tongChiPhiThuThuat, chiPhiThuThuatTrungBinh | maThuThuat, tenThuThuat |
| `Claims` | `product.fact_yeu_cau` | soYeuCau, tongTienTinhPhi, tongTienBaoHiem, tongTienBenhNhan, tienYeuCauTrungBinh, tyLeBaoPhu | trangThaiYeuCau, loaiYeuCau, maChanDoan |
| `ClaimTransactions` | `product.fact_giao_dich` | soGiaoDich, tongTien, tongThanhToan, tongDieuChinh, tongDuNo | loaiGiaoDich, phuongThucThanhToan |

### Join graph

```
Patients ──< Encounters ──< Conditions
   │             │              │
   │             │         DimCondition
   │             │
   │        Organizations    Providers    Payers
   │             │              │           │
   └─────────────┴──────────────┴───────────┘
                 │
           ┌─────┴─────┬──────────┬──────────┐
           ▼           ▼          ▼          ▼
      Medications  Observations Procedures  Claims
           │                                │
      DimMedication                   ClaimTransactions
```

### Views (Cube-side)

| View | Purpose | Includes |
|------|---------|----------|
| `PatientOverview` | Demographics, population stats | Patients + core encounter/condition counts |
| `EncounterAnalytics` | Visit patterns, costs, utilization | Encounters + cost measures, encounter class breakdown |
| `DiseaseAnalytics` | Top conditions, chronic diseases | Conditions + patient demographics |
| `MedicationAnalytics` | Drug utilization, costs | Medications + drug classes, costs |
| `LabAnalytics` | Lab results, vital signs trends | Observations + numeric value stats |
| `ClaimAnalytics` | Insurance, billing, payments | Claims + amounts, coverage, status |

---

## 8. Quality Checks

Must pass before declaring a phase complete:

| # | Check | Passes when |
|---|-------|-------------|
| 1 | Row count raw == staging | `COUNT(*)` matches between raw table and its staging view |
| 2 | No NULL PK | `WHERE id IS NULL` returns 0 |
| 3 | No duplicate PK | `GROUP BY id HAVING COUNT(*) > 1` returns 0 |
| 4 | No orphan FK (key tables) | Every `benh_nhan_id` in facts exists in `dim_benh_nhan` |
| 5 | Valid dates | `thoi_diem_bat_dau <= thoi_diem_ket_thuc` where both non-null |
| 6 | Numeric parse success | All numeric columns cast without error |
| 7 | No negative costs | `WHERE chi_phi < 0` returns 0 (except adjustments) |
| 8 | Metric reconciliation | `SUM(chi_phi)` in fact == `SUM(chi_phi)` in staging (within 1%) |

---

## 9. Makefile Commands

```makefile
make up          # Start all services (docker-compose up -d)
make down        # Stop all services
make logs        # Tail docker logs
make reset-db    # Destroy and recreate database (docker down -v + up)
make load-raw    # Run ingestion pipeline (Python: CSV → raw_synthea)
make transform   # Run SQL transform (raw → staging → mart)
make quality     # Run quality checks
make cube        # Start Cube service, open Playground
make all         # Full pipeline: load-raw → transform → quality → cube
make help        # Show all commands
```

---

## 10. Implementation Phases

### Phase 1: Project Setup
**Goal:** Repo structure + Docker running

- [ ] Create folder structure per section 3
- [ ] Write `.gitignore`, `.env.example`
- [ ] Write `docker-compose.yml` (postgres + cube + adminer)
- [ ] Write `Makefile`
- [ ] `make up` — verify PostgreSQL, Cube Playground, Adminer all accessible
- [ ] Write README.md
- **Check:** `docker ps` shows 3 containers healthy

### Phase 2: Raw Ingestion
**Goal:** 5 core CSV files → `source`

- [ ] Place `patients.csv`, `encounters.csv`, `conditions.csv`, `medications.csv`, `claims.csv` in `data/raw/synthea/`
- [ ] Write `ingestion/` Python modules (main, config, db, file_scanner, validator, loader, logging_config)
- [ ] Create raw schema and tables (all TEXT columns)
- [ ] `make load-raw` — verify row counts match CSV
- **Check:** `SELECT COUNT(*) FROM source.patients` = CSV line count - 1

### Phase 3: Staging
**Goal:** Clean, typed data in `stg`

- [ ] Write `03_create_stg_tables.sql` with 29 tables
- [ ] Each table: snake_case tiếng Việt columns, cast UUID/DATE/NUMERIC/TIMESTAMP, FK constraints
- [ ] `make transform` (staging step)
- **Check:** `SELECT * FROM stg.nt_benh_nhan LIMIT 5` returns clean data

### Phase 4: Mart
**Goal:** Star schema in `product`

- [ ] Write `04_create_dim_tables.sql`: dim_benh_nhan, dim_bao_hiem, dim_chan_doan, dim_don_thuoc, dim_ngay
- [ ] Write `05_create_fact_tables.sql`: fact_luot_kham, fact_chan_doan, fact_don_thuoc, fact_yeu_cau
- [ ] Ensure FK integrity
- **Check:** `SELECT COUNT(*) FROM fact_luot_kham WHERE benh_nhan_id NOT IN (SELECT benh_nhan_id FROM dim_benh_nhan)` = 0

### Phase 5: Cube Semantic Layer
**Goal:** Cube Core queryable

- [ ] Create `cube/` with `cube.js`, `package.json`
- [ ] Write 5 cube files (Patients, Encounters, Conditions, Medications, Claims)
- [ ] Write 3 views (PatientOverview, EncounterAnalytics, DiseaseAnalytics)
- [ ] Test all measures in Cube Playground
- [ ] Verify 8 sample business questions can be answered
- **Check:** Cube Playground returns correct numbers for `Patients.patientCount`, `Encounters.encounterCount`

### Phase 6: Quality & Documentation
**Goal:** Quality gates pass + docs complete

- [ ] Write `07_quality_checks.sql` with all 8 checks
- [ ] `make quality` — all pass
- [ ] Write `metadata/business_glossary.yml` (8+ terms)
- [ ] Write `metadata/metric_catalog.yml` (10+ metrics)
- [ ] Write `metadata/question_examples.yml` (15+ questions)
- [ ] Write all docs under `docs/`
- **Check:** Documentation is self-sufficient for a new engineer to onboard

### Phase 7: Full Dataset (Beyond MVP)
**Goal:** All 18 files processed

- [ ] Repeat Phase 2-4 for remaining 13 CSV files
- [ ] Add remaining cubes: Observations, Procedures, Claims, ClaimTransactions
- [ ] Add remaining views: MedicationAnalytics, LabAnalytics, ClaimAnalytics
- [ ] Add pre-aggregations for performance
- **Check:** Full pipeline runs end-to-end with 18 files

---

## 11. Cube.js Configuration Reference

```javascript
// cube/cube.js
module.exports = {
  // Database connection (from env)
};

// cube/model/cubes/Patients.js — Skeleton
cube('Patients', {
  sql_table: 'product.dim_benh_nhan',

  description: 'Thông tin bệnh nhân',

  pre_aggregations: { /* MVP: skip */ },

  measures: {
    patientCount: {
      sql: 'benh_nhan_id',
      type: 'count_distinct',
      description: 'Số bệnh nhân duy nhất',
      meta: {
        ai_context: 'Tổng số bệnh nhân trong dataset Synthea',
        common_questions: ['Có bao nhiêu bệnh nhân?'],
      },
    },
  },

  dimensions: {
    patientId: {
      sql: 'benh_nhan_id',
      type: 'string',
      primaryKey: true,
      shown: false,
    },
    gender: {
      sql: 'gioi_tinh',
      type: 'string',
      description: 'Giới tính',
    },
    ageGroup: {
      sql: 'nhom_tuoi',
      type: 'string',
      description: 'Nhóm tuổi',
    },
  },

  joins: {
    Encounters: {
      relationship: 'hasMany',
      sql: `${CUBE}.benh_nhan_id = ${Encounters}.benh_nhan_id`,
    },
  },
});
```

```javascript
// cube/model/views/PatientOverview.js — Skeleton
view('PatientOverview', {
  description: '...',

  includes: [
    Patients.patientCount,
    Patients.deceasedCount,
    Patients.avgAge,
  ],

  dimensions: [
    Patients.gender,
    Patients.race,
    Patients.ageGroup,
  ],

  timeDimensions: [Patients.birthDate],
});
```

---

## 12. Metadata YAML Patterns

### business_glossary.yml entry

```yaml
- term: "patient"
  display_name: "Bệnh nhân"
  definition: "Cá nhân có hồ sơ y tế mô phỏng, bao gồm nhân khẩu học, lịch sử khám chữa bệnh, chẩn đoán, thuốc, xét nghiệm và chi phí."
  synonyms: ["bệnh nhân", "người bệnh", "hồ sơ bệnh án"]
  cube: "Patients"
  identity: "patient_id (UUID)"
```

### metric_catalog.yml entry

```yaml
- name: "patient_count"
  display_name: "Số bệnh nhân"
  definition: "Tổng số bệnh nhân duy nhất trong dataset"
  cube: "Patients"
  measure: "Patients.patientCount"
  type: "count"
  unit: "patients"
  business_warning: "Chỉ đếm bệnh nhân trong Synthea dataset, không phải toàn bộ dân số thực"
  allowed_dimensions: ["gender", "race", "age_group", "is_deceased", "city", "state"]
  common_questions:
    - "Có bao nhiêu bệnh nhân?"
    - "Số bệnh nhân theo giới tính?"
```

### question_examples.yml entry

```yaml
- id: "Q004"
  level: "medium"
  question: "Số lượt khám theo loại khám?"
  cube_view: "EncounterAnalytics"
  measures: ["Encounters.encounterCount"]
  dimensions: ["Encounters.encounterClass"]
  filters: []
  order: {"Encounters.encounterCount": "desc"}
```

---

## 13. Environment Variables Reference

```bash
# .env.example — COMMIT THIS FILE

# PostgreSQL
POSTGRES_USER=synthea
POSTGRES_PASSWORD=synthea_pass
POSTGRES_DB=synthea
DATABASE_URL=postgresql://synthea:synthea_pass@localhost:5432/synthea

# Cube Core
CUBEJS_DB_TYPE=postgres
CUBEJS_DB_HOST=postgres
CUBEJS_DB_PORT=5432
CUBEJS_DB_NAME=synthea
CUBEJS_DB_USER=synthea
CUBEJS_DB_PASS=synthea_pass
CUBEJS_API_SECRET=change_me_in_production
CUBEJS_DEV_MODE=true

# Ingestion
DATA_DIR=./data/raw/synthea
INGESTION_MODE=truncate
LOG_LEVEL=INFO
```

---

## 14. Sample Business Questions (for testing)

### Simple
1. How many patients? → `Patients.patientCount`
2. How many encounters? → `Encounters.encounterCount`
3. Total claim cost? → `Encounters.totalClaimCost`

### Medium
4. Encounters by encounter class → `Encounters.encounterCount` × `Encounters.encounterClass`
5. Top 10 conditions → `Conditions.conditionPatientCount` × `Conditions.conditionName` (desc, limit 10)
6. Claim cost by payer → `Encounters.totalClaimCost` × `Payers.payerName`
7. Avg encounter cost by organization → `Encounters.avgEncounterCost` × `Organizations.organizationName`
8. Medications per year → `Medications.medicationOrderCount` × time(Medications.startDate, year)

### Hard
9. Coverage rate by encounter class → `Encounters.coverageRate` × `Encounters.encounterClass`
10. Diabetes patients by age group → `Conditions.conditionPatientCount` × `Patients.ageGroup`, filter: "diabetes"
11. Hypertension → top prescribed meds → `Medications.medicationOrderCount` × `Medications.medicationName`, filter: "hypertension"
12. 30-day readmission after inpatient → `Encounters` with custom SQL/logic (future)
13. Avg cost: chronic vs non-chronic → `Encounters.avgEncounterCost` × `Conditions.isChronic`

---

## 15. Docker Compose Services

| Service | Image | Port | Purpose |
|---------|-------|------|---------|
| `postgres` | `postgres:16-alpine` | 5432 | Database (source + stg + product) |
| `cube` | `cubejs/cube:latest` | 4000 (API), 3000 (Playground) | Semantic layer |
| `adminer` | `adminer:latest` | 8080 | Web DB admin GUI |

---

## 16. Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **DB** | PostgreSQL 16 | Mature, rich types (UUID, JSONB, TIMESTAMPTZ), great Cube support |
| **Ingestion** | Python (psycopg2) + COPY | Faster than INSERT, better logging than raw psql |
| **Staging** | SQL VIEWs (not materialized) | MVP: data is small, views auto-reflect raw changes |
| **Mart** | SQL TABLEs (INSERT) | Full rebuild on each transform (truncate + insert); SCD Type 1 |
| **Cube** | Cube Core (OSS) | Best semantic layer for headless BI + future LLM integration |
| **Time** | UTC everywhere | Standard practice; Cube handles TZ conversion for users |
| **Keys** | UUID (natural) + BIGSERIAL (surrogate) | UUID from Synthea is stable; surrogate keys for dimension performance |
| **Metadata** | YAML files | Human-readable, LLM-friendly, easy to version control |
| **Ngôn ngữ DB** | Tiếng Việt (viết tắt) | Khách hàng Việt Nam; schema/bảng/cột/comment đều tiếng Việt, code Python/JS dùng tiếng Anh |

---

## 17. Quick Start (for new team members)

```bash
# 1. Clone
git clone <repo-url> && cd synthea-cube-analytics

# 2. Setup env
cp .env.example .env
# Edit .env if needed (defaults work for local dev)

# 3. Place Synthea CSV files
mkdir -p data/raw/synthea
# Copy/generate 5 core CSV files into data/raw/synthea/

# 4. Start services
make up

# 5. Full pipeline
make all

# 6. Explore
# Cube Playground: http://localhost:3000
# Adminer: http://localhost:8080 (system: PostgreSQL, server: postgres, user/pass: synthea/synthea_pass, db: synthea)

# Các schema chính trong database:
# source   — Raw data mirror (18 bảng CSV gốc, tất cả TEXT)
# stg      — Staging (29 bảng thiết kế, typed, snake_case tiếng Việt)
#           dm_* = Danh mục, nt_* = Nền tảng, ls_* = Lâm sàng
#           bh_* = Bảo hiểm, tt_* = Thanh toán, ha_* = Hình ảnh
# product  — Mart (dim_*, fact_* cho reporting & Cube Core)
```

---

# context-mode — MANDATORY routing rules

context-mode MCP tools available. Rules protect context window from flooding. One unrouted command dumps 56 KB into context.

## Think in Code — MANDATORY

Analyze/count/filter/compare/search/parse/transform data: **write code** via `context-mode_ctx_execute(language, code)`, `console.log()` only the answer. Do NOT read raw data into context. PROGRAM the analysis, not COMPUTE it. Pure JavaScript — Node.js built-ins only (`fs`, `path`, `child_process`). `try/catch`, handle `null`/`undefined`. One script replaces ten tool calls.

## BLOCKED — do NOT attempt

### curl / wget — BLOCKED
Shell `curl`/`wget` intercepted and blocked. Do NOT retry.
Use: `context-mode_ctx_fetch_and_index(url, source)` or `context-mode_ctx_execute(language: "javascript", code: "const r = await fetch(...)")`

### Inline HTTP — BLOCKED
`fetch('http`, `requests.get(`, `requests.post(`, `http.get(`, `http.request(` — intercepted. Do NOT retry.
Use: `context-mode_ctx_execute(language, code)` — only stdout enters context

### Direct web fetching — BLOCKED
Use: `context-mode_ctx_fetch_and_index(url, source)` then `context-mode_ctx_search(queries)`

## REDIRECTED — use sandbox

### Shell (>20 lines output)
Shell ONLY for: `git`, `mkdir`, `rm`, `mv`, `cd`, `ls`, `npm install`, `pip install`.
Otherwise: `context-mode_ctx_batch_execute(commands, queries)` or `context-mode_ctx_execute(language: "javascript", code: "...")`. Use `language: "shell"` only when code matches the host shell.

### File reading (for analysis)
Reading to **edit** → reading correct. Reading to **analyze/explore/summarize** → `context-mode_ctx_execute_file(path, language, code)`.

### grep / search (large results)
Use `context-mode_ctx_execute(language: "javascript", code: "...")` in sandbox for portable filtering/counting.

## Tool selection

0. **MEMORY**: `context-mode_ctx_search(sort: "timeline")` — after resume, check prior context before asking user.
1. **GATHER**: `context-mode_ctx_batch_execute(commands, queries)` — runs all commands, auto-indexes, returns search. ONE call replaces 30+. Each command: `{label: "header", command: "..."}`.
2. **FOLLOW-UP**: `context-mode_ctx_search(queries: ["q1", "q2", ...])` — all questions as array, ONE call (default relevance mode).
3. **PROCESSING**: `context-mode_ctx_execute(language, code)` | `context-mode_ctx_execute_file(path, language, code)` — sandbox, only stdout enters context.
4. **WEB**: `context-mode_ctx_fetch_and_index(url, source)` then `context-mode_ctx_search(queries)` — raw HTML never enters context.
5. **INDEX**: `context-mode_ctx_index(content, source)` — store in FTS5 for later search.

## Parallel I/O batches

For multi-URL fetches or multi-API calls, **always** include `concurrency: N` (1-8):

- `context-mode_ctx_batch_execute(commands: [3+ network commands], concurrency: 5)` — gh, curl, dig, docker inspect, multi-region cloud queries
- `context-mode_ctx_fetch_and_index(requests: [{url, source}, ...], concurrency: 5)` — multi-URL batch fetch

**Use concurrency 4-8** for I/O-bound work (network calls, API queries). **Keep concurrency 1** for CPU-bound (npm test, build, lint) or commands sharing state (ports, lock files, same-repo writes).

GitHub API rate-limit: cap at 4 for `gh` calls.

## Output

Write artifacts to FILES — never inline. Return: file path + 1-line description.
Descriptive source labels for `search(source: "label")`.

## Session Continuity

Skills, roles, and decisions persist for the entire session. Do not abandon them as the conversation grows.

## Memory

Session history is persistent and searchable. On resume, search BEFORE asking the user:

| Need | Command |
|------|---------|
| What did we decide? | `context-mode_ctx_search(queries: ["decision"], source: "decision", sort: "timeline")` |
| What constraints exist? | `context-mode_ctx_search(queries: ["constraint"], source: "constraint")` |

DO NOT ask "what were we working on?" — SEARCH FIRST.
If search returns 0 results, proceed as a fresh session.

## ctx commands

| Command | Action |
|---------|--------|
| `ctx stats` | Call `stats` MCP tool, display full output verbatim |
| `ctx doctor` | Call `doctor` MCP tool, run returned shell command, display as checklist |
| `ctx upgrade` | Call `upgrade` MCP tool, run returned shell command, display as checklist |
| `ctx purge` | Call `purge` MCP tool with confirm: true. Warns before wiping knowledge base. |

After /clear or /compact: knowledge base and session stats preserved. Use `ctx purge` to start fresh.

*Last updated: 2026-08-10 | Project phase: Design updated — Vietnamese-first naming, ready for scaffold*

