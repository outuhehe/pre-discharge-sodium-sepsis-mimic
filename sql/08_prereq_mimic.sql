-- 08_prereq_mimic.sql
-- DuckDB input fingerprint check; required relation presence is checked in run_sodium_all.py.
SELECT 'mimiciv_hosp.patients' AS relation, 364627 AS expected, count(*) AS actual,
       CASE WHEN count(*) = 364627 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END AS verdict
FROM mimiciv_hosp.patients
UNION ALL
SELECT 'mimiciv_hosp.admissions', 546028, count(*),
       CASE WHEN count(*) = 546028 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END
FROM mimiciv_hosp.admissions
UNION ALL
SELECT 'mimiciv_icu.icustays', 94458, count(*),
       CASE WHEN count(*) = 94458 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END
FROM mimiciv_icu.icustays
ORDER BY 1;
