-- 99_na_d3.sql : last serum sodium within 72 h of hospital admission (hospital day 3)
-- Cohort: work_dlab.t1_pf (18,467 sepsis survivors, locked v13 cohort)
-- itemid 50983 verified below (C5); window [admittime, admittime+72h] (B2/B3)
-- Materialized into work_b86.na_d3 with index on hadm_id (A3); no real-year filter (C1)
SET statement_timeout = '1800s';

\echo '=== C5 itemid verification ==='
SELECT itemid, label, fluid, category
FROM mimiciv_hosp.d_labitems
WHERE itemid = 50983;

CREATE SCHEMA IF NOT EXISTS work_b86;

DROP TABLE IF EXISTS work_b86.na_d3;
CREATE TABLE work_b86.na_d3 AS
SELECT DISTINCT ON (t.hadm_id)
       t.hadm_id,
       l.valuenum  AS na_d3,
       l.charttime AS na_d3_time
FROM work_dlab.t1_pf t
JOIN mimiciv_hosp.admissions a ON a.hadm_id = t.hadm_id
JOIN work_dlab.lab_slice l  ON l.hadm_id = t.hadm_id
WHERE l.itemid = 50983
  AND l.valuenum IS NOT NULL
  AND l.valuenum BETWEEN 90 AND 190
  AND lower(l.valueuom) IN ('meq/l', 'mmol/l')
  AND l.charttime >= a.admittime
  AND l.charttime <= a.admittime + interval '72 hour'
ORDER BY t.hadm_id, l.charttime DESC, l.specimen_id DESC;

CREATE INDEX ix_b86_nad3_hadm ON work_b86.na_d3 (hadm_id);

\echo '=== E1 row counts ==='
SELECT 'cohort' AS t, count(*) AS n, count(DISTINCT hadm_id) AS d FROM work_dlab.t1_pf
UNION ALL
SELECT 'na_d3', count(*), count(DISTINCT hadm_id) FROM work_b86.na_d3
UNION ALL
SELECT 'adm_na', count(*), count(DISTINCT hadm_id) FROM work_dlab.adm_na;

\echo '=== sanity: d3 value range and hours from admission ==='
SELECT round(min(na_d3)::numeric, 1) AS mn,
       round(max(na_d3)::numeric, 1) AS mx,
       round(avg(na_d3)::numeric, 2) AS mean_d3
FROM work_b86.na_d3;