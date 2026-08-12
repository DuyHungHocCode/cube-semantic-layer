-- ============================================================
-- 10_migrate_core_analytics.sql
-- Nâng staging đã tồn tại lên contract cần cho product giai đoạn 1.
-- Không tạo lại schema và không thay đổi source.
-- ============================================================

\set ON_ERROR_STOP on

BEGIN;

ALTER TABLE stg.dm_to_chuc
    ADD COLUMN IF NOT EXISTS dia_chi VARCHAR(300);

UPDATE stg.dm_to_chuc tc
SET dia_chi = NULLIF(s.ADDRESS, '')
FROM source.organizations s
WHERE tc.to_chuc_id = NULLIF(s.Id, '')::uuid
  AND tc.dia_chi IS DISTINCT FROM NULLIF(s.ADDRESS, '');

ALTER TABLE stg.ls_xet_nghiem
    ADD COLUMN IF NOT EXISTS hash_nguon CHAR(32);

INSERT INTO stg.dm_concept_domain (
    concept_id, domain_code, semantic_class, nguon_phan_loai
)
SELECT DISTINCT
    c.concept_id,
    'procedure_reason',
    'unknown',
    'source_description'
FROM source.procedures s
JOIN stg.dm_code_system cs ON cs.system_code = 'SNOMED'
JOIN stg.dm_concept c
  ON c.code_system_id = cs.code_system_id
 AND c.concept_code = NULLIF(s.REASONCODE, '')
WHERE NULLIF(s.REASONCODE, '') IS NOT NULL
ON CONFLICT DO NOTHING;

COMMIT;

-- Nạp lại clinical staging để tạo hash_nguon deterministic từ source.
\ir 06_load_ls.sql

BEGIN;

ALTER TABLE stg.ls_chan_doan
    ALTER COLUMN hash_nguon TYPE CHAR(32) USING hash_nguon::char(32),
    ALTER COLUMN hash_nguon SET NOT NULL;
ALTER TABLE stg.ls_don_thuoc
    ALTER COLUMN hash_nguon TYPE CHAR(32) USING hash_nguon::char(32),
    ALTER COLUMN hash_nguon SET NOT NULL;
ALTER TABLE stg.ls_xet_nghiem
    ALTER COLUMN hash_nguon TYPE CHAR(32) USING hash_nguon::char(32),
    ALTER COLUMN hash_nguon SET NOT NULL;
ALTER TABLE stg.ls_thu_thuat
    ALTER COLUMN hash_nguon TYPE CHAR(32) USING hash_nguon::char(32),
    ALTER COLUMN hash_nguon SET NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_ls_chan_doan_hash_nguon') THEN
        ALTER TABLE stg.ls_chan_doan ADD CONSTRAINT uq_ls_chan_doan_hash_nguon UNIQUE (hash_nguon);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_ls_don_thuoc_hash_nguon') THEN
        ALTER TABLE stg.ls_don_thuoc ADD CONSTRAINT uq_ls_don_thuoc_hash_nguon UNIQUE (hash_nguon);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_ls_xet_nghiem_hash_nguon') THEN
        ALTER TABLE stg.ls_xet_nghiem ADD CONSTRAINT uq_ls_xet_nghiem_hash_nguon UNIQUE (hash_nguon);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_ls_thu_thuat_hash_nguon') THEN
        ALTER TABLE stg.ls_thu_thuat ADD CONSTRAINT uq_ls_thu_thuat_hash_nguon UNIQUE (hash_nguon);
    END IF;
END $$;

CREATE OR REPLACE VIEW stg.vw_cach_ly_core AS
SELECT
    'luot_kham'::varchar(30) AS loai_su_kien,
    luot_kham_id::text AS khoa_nguon,
    'thoi_diem_ket_thuc_truoc_bat_dau'::varchar(100) AS ly_do,
    thoi_diem_bat_dau,
    thoi_diem_ket_thuc
FROM stg.nt_luot_kham
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau
UNION ALL
SELECT
    'chan_doan', hash_nguon::text, 'ngay_ket_thuc_truoc_bat_dau',
    ngay_bat_dau::timestamptz, ngay_ket_thuc::timestamptz
FROM stg.ls_chan_doan
WHERE ngay_ket_thuc < ngay_bat_dau
UNION ALL
SELECT
    'ke_don_thuoc', hash_nguon::text, 'thoi_diem_ket_thuc_truoc_bat_dau',
    thoi_diem_bat_dau, thoi_diem_ket_thuc
FROM stg.ls_don_thuoc
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau
UNION ALL
SELECT
    'thu_thuat', hash_nguon::text, 'thoi_diem_ket_thuc_truoc_bat_dau',
    thoi_diem_bat_dau, thoi_diem_ket_thuc
FROM stg.ls_thu_thuat
WHERE thoi_diem_ket_thuc < thoi_diem_bat_dau;

COMMENT ON VIEW stg.vw_cach_ly_core IS 'Các event Core Analytics có ngày kết thúc trước ngày bắt đầu; giữ nguyên dòng nguồn nhưng không tính duration';

COMMIT;
