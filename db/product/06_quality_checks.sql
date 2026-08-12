-- ============================================================
-- 06_quality_checks.sql
-- Quality gate giai đoạn 1: Core Analytics
-- Script trả mã lỗi nếu bất kỳ kiểm tra bắt buộc nào không đạt.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

CREATE TEMP TABLE ket_qua_kiem_tra (
    nhom_kiem_tra       VARCHAR(30) NOT NULL,
    ten_kiem_tra        VARCHAR(150) NOT NULL,
    dat                 BOOLEAN NOT NULL,
    gia_tri_thuc_te     NUMERIC,
    gia_tri_ky_vong     NUMERIC,
    chi_tiet            TEXT
) ON COMMIT DROP;

-- ============================================================
-- 1. Row count theo grain
-- ============================================================
INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'patients → dim_benh_nhan', COUNT(*) = (SELECT COUNT(*) - 2 FROM product.dim_benh_nhan),
       COUNT(*), (SELECT COUNT(*) - 2 FROM product.dim_benh_nhan), 'Loại 2 member kỹ thuật khỏi dimension'
FROM source.patients;

INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'encounters → fact_luot_kham', COUNT(*) = (SELECT COUNT(*) FROM product.fact_luot_kham),
       COUNT(*), (SELECT COUNT(*) FROM product.fact_luot_kham), NULL
FROM source.encounters;

INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'conditions → fact_chan_doan', COUNT(*) = (SELECT COUNT(*) FROM product.fact_chan_doan),
       COUNT(*), (SELECT COUNT(*) FROM product.fact_chan_doan), NULL
FROM source.conditions;

INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'medications → fact_ke_don_thuoc', COUNT(*) = (SELECT COUNT(*) FROM product.fact_ke_don_thuoc),
       COUNT(*), (SELECT COUNT(*) FROM product.fact_ke_don_thuoc), NULL
FROM source.medications;

INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'observations → fact_quan_sat', COUNT(*) = (SELECT COUNT(*) FROM product.fact_quan_sat),
       COUNT(*), (SELECT COUNT(*) FROM product.fact_quan_sat), 'Dòng nguồn trùng vẫn được giữ bằng số thứ tự trong hash'
FROM source.observations;

INSERT INTO ket_qua_kiem_tra
SELECT 'row_count', 'procedures → fact_thu_thuat', COUNT(*) = (SELECT COUNT(*) FROM product.fact_thu_thuat),
       COUNT(*), (SELECT COUNT(*) FROM product.fact_thu_thuat), NULL
FROM source.procedures;

-- ============================================================
-- 2. Business key và member kỹ thuật
-- ============================================================
WITH loi AS (
    SELECT COUNT(*) FILTER (WHERE benh_nhan_id IS NULL) + COUNT(*) - COUNT(DISTINCT benh_nhan_id) AS so_loi
    FROM product.dim_benh_nhan
)
INSERT INTO ket_qua_kiem_tra
SELECT 'business_key', 'dim_benh_nhan không NULL/trùng business key', so_loi = 0, so_loi, 0, NULL FROM loi;

WITH loi AS (
    SELECT
        (SELECT COUNT(*) - COUNT(DISTINCT luot_kham_id) FROM product.fact_luot_kham) +
        (SELECT COUNT(*) - COUNT(DISTINCT hash_nguon) FROM product.fact_chan_doan) +
        (SELECT COUNT(*) - COUNT(DISTINCT hash_nguon) FROM product.fact_ke_don_thuoc) +
        (SELECT COUNT(*) - COUNT(DISTINCT hash_nguon) FROM product.fact_quan_sat) +
        (SELECT COUNT(*) - COUNT(DISTINCT hash_nguon) FROM product.fact_thu_thuat) AS so_loi
)
INSERT INTO ket_qua_kiem_tra
SELECT 'business_key', 'Fact không trùng business key/hash_nguon', so_loi = 0, so_loi, 0, NULL FROM loi;

WITH thanh_vien AS (
    SELECT 'dim_ngay' AS bang, ngay_sk::bigint AS sk FROM product.dim_ngay WHERE ngay_sk IN (-1, 0)
    UNION ALL SELECT 'dim_benh_nhan', bn_sk FROM product.dim_benh_nhan WHERE bn_sk IN (-1, 0)
    UNION ALL SELECT 'dim_dia_ly', dia_ly_sk FROM product.dim_dia_ly WHERE dia_ly_sk IN (-1, 0)
    UNION ALL SELECT 'dim_to_chuc', to_chuc_sk FROM product.dim_to_chuc WHERE to_chuc_sk IN (-1, 0)
    UNION ALL SELECT 'dim_nhan_vien', nhan_vien_sk FROM product.dim_nhan_vien WHERE nhan_vien_sk IN (-1, 0)
    UNION ALL SELECT 'dim_bao_hiem', bao_hiem_sk FROM product.dim_bao_hiem WHERE bao_hiem_sk IN (-1, 0)
    UNION ALL SELECT 'dim_loai_kham', loai_kham_sk FROM product.dim_loai_kham WHERE loai_kham_sk IN (-1, 0)
    UNION ALL SELECT 'dim_chan_doan', chan_doan_sk FROM product.dim_chan_doan WHERE chan_doan_sk IN (-1, 0)
    UNION ALL SELECT 'dim_thuoc', thuoc_sk FROM product.dim_thuoc WHERE thuoc_sk IN (-1, 0)
    UNION ALL SELECT 'dim_quan_sat', quan_sat_sk FROM product.dim_quan_sat WHERE quan_sat_sk IN (-1, 0)
    UNION ALL SELECT 'dim_thu_thuat', thu_thuat_sk FROM product.dim_thu_thuat WHERE thu_thuat_sk IN (-1, 0)
)
INSERT INTO ket_qua_kiem_tra
SELECT 'technical_member', 'Mọi dimension có member 0 và -1', COUNT(*) = 22, COUNT(*), 22, NULL
FROM thanh_vien;

-- ============================================================
-- 3. FK, bao gồm encounter link không khai báo FK vật lý
-- ============================================================
WITH loi AS (
    SELECT COUNT(*) AS so_loi
    FROM (
        SELECT bn_sk FROM product.fact_luot_kham f WHERE NOT EXISTS (SELECT 1 FROM product.dim_benh_nhan d WHERE d.bn_sk = f.bn_sk)
        UNION ALL SELECT bn_sk FROM product.fact_chan_doan f WHERE NOT EXISTS (SELECT 1 FROM product.dim_benh_nhan d WHERE d.bn_sk = f.bn_sk)
        UNION ALL SELECT bn_sk FROM product.fact_ke_don_thuoc f WHERE NOT EXISTS (SELECT 1 FROM product.dim_benh_nhan d WHERE d.bn_sk = f.bn_sk)
        UNION ALL SELECT bn_sk FROM product.fact_quan_sat f WHERE NOT EXISTS (SELECT 1 FROM product.dim_benh_nhan d WHERE d.bn_sk = f.bn_sk)
        UNION ALL SELECT bn_sk FROM product.fact_thu_thuat f WHERE NOT EXISTS (SELECT 1 FROM product.dim_benh_nhan d WHERE d.bn_sk = f.bn_sk)
    ) x
)
INSERT INTO ket_qua_kiem_tra
SELECT 'fk', 'Mọi bn_sk trong fact trỏ đến dim_benh_nhan', so_loi = 0, so_loi, 0, NULL FROM loi;

WITH loi AS (
    SELECT COUNT(*) AS so_loi
    FROM (
        SELECT luot_kham_sk FROM product.fact_chan_doan f
        WHERE luot_kham_sk <> 0 AND NOT EXISTS (SELECT 1 FROM product.fact_luot_kham lk WHERE lk.luot_kham_sk = f.luot_kham_sk)
        UNION ALL
        SELECT luot_kham_sk FROM product.fact_ke_don_thuoc f
        WHERE luot_kham_sk <> 0 AND NOT EXISTS (SELECT 1 FROM product.fact_luot_kham lk WHERE lk.luot_kham_sk = f.luot_kham_sk)
        UNION ALL
        SELECT luot_kham_sk FROM product.fact_quan_sat f
        WHERE luot_kham_sk <> 0 AND NOT EXISTS (SELECT 1 FROM product.fact_luot_kham lk WHERE lk.luot_kham_sk = f.luot_kham_sk)
        UNION ALL
        SELECT luot_kham_sk FROM product.fact_thu_thuat f
        WHERE luot_kham_sk <> 0 AND NOT EXISTS (SELECT 1 FROM product.fact_luot_kham lk WHERE lk.luot_kham_sk = f.luot_kham_sk)
    ) x
)
INSERT INTO ket_qua_kiem_tra
SELECT 'fk', 'Encounter link trong clinical fact hợp lệ hoặc bằng 0', so_loi = 0, so_loi, 0, NULL FROM loi;

WITH loi AS (
    SELECT
        (SELECT COUNT(*) FROM product.fact_luot_kham f WHERE NOT EXISTS (SELECT 1 FROM product.dim_loai_kham d WHERE d.loai_kham_sk = f.loai_kham_sk)) +
        (SELECT COUNT(*) FROM product.fact_chan_doan f WHERE NOT EXISTS (SELECT 1 FROM product.dim_chan_doan d WHERE d.chan_doan_sk = f.chan_doan_sk)) +
        (SELECT COUNT(*) FROM product.fact_ke_don_thuoc f WHERE NOT EXISTS (SELECT 1 FROM product.dim_thuoc d WHERE d.thuoc_sk = f.thuoc_sk)) +
        (SELECT COUNT(*) FROM product.fact_quan_sat f WHERE NOT EXISTS (SELECT 1 FROM product.dim_quan_sat d WHERE d.quan_sat_sk = f.quan_sat_sk)) +
        (SELECT COUNT(*) FROM product.fact_thu_thuat f WHERE NOT EXISTS (SELECT 1 FROM product.dim_thu_thuat d WHERE d.thu_thuat_sk = f.thu_thuat_sk)) AS so_loi
)
INSERT INTO ket_qua_kiem_tra
SELECT 'fk', 'Mọi mã nghiệp vụ trong fact trỏ đến dimension', so_loi = 0, so_loi, 0, NULL FROM loi;

-- ============================================================
-- 4. Ngày và khoảng thời gian
-- ============================================================
WITH doi_chieu AS (
    SELECT
        (SELECT COUNT(*) FROM product.fact_luot_kham WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau) +
        (SELECT COUNT(*) FROM stg.ls_chan_doan WHERE ngay_ket_thuc < ngay_bat_dau) +
        (SELECT COUNT(*) FROM product.fact_ke_don_thuoc WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau) +
        (SELECT COUNT(*) FROM product.fact_thu_thuat WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau) AS so_ngay_loi,
        (SELECT COUNT(*) FROM stg.vw_cach_ly_core) AS so_dong_cach_ly
)
INSERT INTO ket_qua_kiem_tra
SELECT 'date', 'Mọi khoảng thời gian không hợp lệ được quarantine', so_ngay_loi = so_dong_cach_ly,
       so_dong_cach_ly, so_ngay_loi, 'Dòng quarantine vẫn được giữ trong fact; duration để NULL'
FROM doi_chieu;

WITH loi AS (
    SELECT COUNT(*) AS so_loi
    FROM product.fact_luot_kham
    WHERE tuoi_tai_luot_kham < 0
       OR tuoi_tai_luot_kham > 130
)
INSERT INTO ket_qua_kiem_tra
SELECT 'date', 'Tuổi tại lượt khám trong khoảng 0-130', so_loi = 0, so_loi, 0, NULL FROM loi;

-- ============================================================
-- 5. Chi phí và reconciliation
-- ============================================================
WITH loi AS (
    SELECT
        (SELECT COUNT(*) FROM product.fact_luot_kham
         WHERE chi_phi_co_ban < 0 OR tong_chi_phi_claim < 0 OR tien_bh_chi_tra < 0 OR tien_tu_tra < 0) +
        (SELECT COUNT(*) FROM product.fact_ke_don_thuoc
         WHERE chi_phi_co_ban < 0 OR tong_chi_phi < 0 OR tien_bh_chi_tra < 0) +
        (SELECT COUNT(*) FROM product.fact_thu_thuat WHERE chi_phi_co_ban < 0) AS so_loi
)
INSERT INTO ket_qua_kiem_tra
SELECT 'cost', 'Không có chi phí âm trong fact core', so_loi = 0, so_loi, 0,
       'Không âm thầm ép số âm về 0' FROM loi;

WITH doi_chieu AS (
    SELECT
        COALESCE((SELECT SUM(tong_chi_phi_claim) FROM stg.nt_luot_kham), 0) AS stg_value,
        COALESCE((SELECT SUM(tong_chi_phi_claim) FROM product.fact_luot_kham), 0) AS product_value
)
INSERT INTO ket_qua_kiem_tra
SELECT 'reconciliation', 'Tổng claim lượt khám khớp staging', ABS(stg_value - product_value) <= 0.01,
       product_value, stg_value, 'Tolerance tuyệt đối 0.01 USD' FROM doi_chieu;

WITH doi_chieu AS (
    SELECT
        COALESCE((SELECT SUM(tien_bh_chi_tra) FROM stg.nt_luot_kham), 0) AS stg_value,
        COALESCE((SELECT SUM(tien_bh_chi_tra) FROM product.fact_luot_kham), 0) AS product_value
)
INSERT INTO ket_qua_kiem_tra
SELECT 'reconciliation', 'Tổng bảo hiểm lượt khám khớp staging', ABS(stg_value - product_value) <= 0.01,
       product_value, stg_value, 'Tolerance tuyệt đối 0.01 USD' FROM doi_chieu;

WITH doi_chieu AS (
    SELECT
        COALESCE((SELECT SUM(tong_chi_phi) FROM stg.ls_don_thuoc), 0) AS stg_value,
        COALESCE((SELECT SUM(tong_chi_phi) FROM product.fact_ke_don_thuoc), 0) AS product_value
)
INSERT INTO ket_qua_kiem_tra
SELECT 'reconciliation', 'Tổng chi phí thuốc khớp staging', ABS(stg_value - product_value) <= 0.01,
       product_value, stg_value, 'Tolerance tuyệt đối 0.01 USD' FROM doi_chieu;

WITH doi_chieu AS (
    SELECT
        COALESCE((SELECT SUM(chi_phi_co_ban) FROM stg.ls_thu_thuat), 0) AS stg_value,
        COALESCE((SELECT SUM(chi_phi_co_ban) FROM product.fact_thu_thuat), 0) AS product_value
)
INSERT INTO ket_qua_kiem_tra
SELECT 'reconciliation', 'Tổng chi phí thủ thuật khớp staging', ABS(stg_value - product_value) <= 0.01,
       product_value, stg_value, 'Tolerance tuyệt đối 0.01 USD' FROM doi_chieu;

-- In toàn bộ kết quả trước khi dừng pipeline nếu có lỗi.
SELECT
    nhom_kiem_tra,
    ten_kiem_tra,
    CASE WHEN dat THEN 'ĐẠT' ELSE 'KHÔNG ĐẠT' END AS ket_qua,
    gia_tri_thuc_te,
    gia_tri_ky_vong,
    chi_tiet
FROM ket_qua_kiem_tra
ORDER BY dat, nhom_kiem_tra, ten_kiem_tra;

DO $$
DECLARE
    so_kiem_tra_loi INTEGER;
BEGIN
    SELECT COUNT(*) INTO so_kiem_tra_loi
    FROM ket_qua_kiem_tra
    WHERE NOT dat;

    IF so_kiem_tra_loi > 0 THEN
        RAISE EXCEPTION 'Quality gate Core Analytics không đạt: % kiểm tra lỗi', so_kiem_tra_loi;
    END IF;
END $$;

COMMIT;
