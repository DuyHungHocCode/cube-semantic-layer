-- ============================================================
-- 00_init_schemas.sql
-- Synthea-Cube-Analytics — Initialize Database Schemas
-- ============================================================
-- Run this script FIRST to set up the database environment.
--
-- Usage:
--   psql -U synthea -d synthea -f db/00_init_schemas.sql
--
-- Schemas:
--   source  — Dữ liệu thô từ CSV (PascalCase, tất cả TEXT), mirror 1-1 với CSV
--   stg     — Tầng staging: snake_case tiếng Việt, cast kiểu, chuẩn hóa
--             Chứa toàn bộ bảng thiết kế:
--               dm_*  — Danh mục (code_system, concept, to_chuc, nhan_vien...)
--               nt_*  — Nền tảng (benh_nhan, luot_kham)
--               ls_*  — Lâm sàng (chan_doan, don_thuoc, xet_nghiem...)
--               bh_*  — Bảo hiểm (giai_doan, don_vi_chi_tra)
--               tt_*  — Thanh toán (yeu_cau, trach_nhiem, giao_dich...)
--               ha_*  — Hình ảnh (phien_chup, anh)
--   product — Star schema mart (dim_* + fact_*) cho reporting & Cube Core
-- ============================================================

-- ------------------------------------------------------------
-- Extensions
-- ------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

-- ------------------------------------------------------------
-- Schema: source — Dữ liệu thô từ CSV
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS source;
COMMENT ON SCHEMA source IS 'Dữ liệu thô từ CSV. Giữ nguyên tên cột nguồn (PascalCase, TEXT). Không business logic.';

-- ------------------------------------------------------------
-- Schema: stg — Tầng staging (đã làm sạch, cast kiểu, chuẩn hóa)
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS stg;
COMMENT ON SCHEMA stg IS 'Tầng staging: cột snake_case tiếng Việt, cast kiểu (UUID, DATE, NUMERIC), computed fields. Chứa toàn bộ bảng thiết kế chuẩn hóa (dm_*, nt_*, ls_*, bh_*, tt_*, ha_*).';

-- ------------------------------------------------------------
-- Schema: product — Tầng mart (star schema cho reporting)
-- ------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS product;
COMMENT ON SCHEMA product IS 'Star schema mart: dim_* và fact_* tables cho reporting & Cube Core.';

-- ------------------------------------------------------------
-- Grant privileges
-- ------------------------------------------------------------
GRANT ALL ON SCHEMA source, stg, product TO synthea;
ALTER DEFAULT PRIVILEGES IN SCHEMA source GRANT ALL ON TABLES TO synthea;
ALTER DEFAULT PRIVILEGES IN SCHEMA stg GRANT ALL ON TABLES TO synthea;
ALTER DEFAULT PRIVILEGES IN SCHEMA product GRANT ALL ON TABLES TO synthea;

-- ------------------------------------------------------------
-- Verification
-- ------------------------------------------------------------
-- SELECT schema_name FROM information_schema.schemata
-- WHERE schema_name IN ('source', 'stg', 'product')
-- ORDER BY schema_name;
