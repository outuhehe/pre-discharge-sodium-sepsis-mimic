-- 09_prereq_eicu.sql
-- DuckDB input fingerprint check; required relation presence is checked in run_sodium_all.py.
SELECT 'eicu_crd.patient' AS relation, 200859 AS expected, count(*) AS actual,
       CASE WHEN count(*) = 200859 THEN 'OK' ELSE 'MISMATCH: different eICU release or a partial load' END AS verdict
FROM eicu_crd.patient;
