-- dlab_12_drop_audit.sql
-- Purpose: three audits before the drop (peak minus discharge sodium) enters the main text
--   (1) where negative values (min = -19) come from: what records have peak < discharge sodium
--   (2) whether the time ordering of peak and discharge sodium holds
--   (3) whether the mortality direction across drop strata within 142-145 is actually driven by peak
-- Discipline: single join to the stage 10 hot slice, no correlated subquery
-- scanning labevents row by row
SET statement_timeout = '1800s';

DROP TABLE IF EXISTS work_dlab.na_peak2;
CREATE TABLE work_dlab.na_peak2 AS
WITH pk AS (
    SELECT l.hadm_id, l.valuenum, l.charttime,
           ROW_NUMBER() OVER (PARTITION BY l.hadm_id
                              ORDER BY l.valuenum DESC, l.charttime DESC, l.specimen_id DESC) AS rn
    FROM work_dlab.panel p
    JOIN work_dlab.lab_hot l ON l.hadm_id = p.hadm_id
    WHERE p.sepsis3
      AND p.discharge_location <> 'HOSPICE'
      AND l.itemid = 50983
      AND l.valuenum IS NOT NULL
      AND l.charttime >= p.admittime
      AND l.charttime <  p.dischtime - interval '24 hour'
),
dis AS (
    SELECT hadm_id, valuenum AS na_dis, charttime AS na_dis_time
    FROM work_dlab.dis_lab WHERE itemid = 50983
)
SELECT p.hadm_id, p.valuenum AS na_peak, p.charttime AS peak_time,
       d.na_dis, d.na_dis_time,
       ROUND((EXTRACT(EPOCH FROM (d.na_dis_time - p.charttime))/3600.0)::numeric, 2) AS gap_hours
FROM pk p
JOIN dis d ON d.hadm_id = p.hadm_id
WHERE p.rn = 1;

CREATE INDEX ix_napeak2 ON work_dlab.na_peak2 (hadm_id);

DROP TABLE IF EXISTS work_dlab.na_drop2;
CREATE TABLE work_dlab.na_drop2 AS
SELECT f.hadm_id, f.subject_id, f.death30, f.band, f.is_home,
       f.na AS na_dis, k.na_peak, k.peak_time, k.na_dis_time, k.gap_hours,
       ROUND((k.na_peak - f.na)::numeric, 1) AS drop_na
FROM work_dlab.t1_pf f
LEFT JOIN work_dlab.na_peak2 k ON k.hadm_id = f.hadm_id;

CREATE INDEX ix_nadrop2 ON work_dlab.na_drop2 (hadm_id);

\echo '=== (1)-A) Size of the negative side: how many cases and events with drop < 0 ==='
SELECT CASE WHEN drop_na IS NULL THEN 'missing'
            WHEN drop_na < 0 THEN 'neg (<0)'
            WHEN drop_na = 0 THEN 'zero'
            ELSE 'pos (>0)' END AS grp,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.na_drop2 GROUP BY 1 ORDER BY 1;

\echo '=== (1)-B) The 15 most extreme negatives (peak < discharge sodium) ==='
SELECT hadm_id, na_peak, na_dis, drop_na, gap_hours, death30
FROM work_dlab.na_drop2
WHERE drop_na < 0
ORDER BY drop_na ASC
LIMIT 15;

\echo '=== (1)-C) Sampling density on the peak side among negatives (only a few sodium values) ==='
SELECT CASE WHEN drop_na < 0 THEN 'neg' ELSE 'non-neg' END AS grp,
       count(*) AS n,
       ROUND(AVG(n_peak_vals)::numeric, 1) AS mean_n_peak_vals,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY n_peak_vals)::numeric, 1) AS median_n
FROM (
    SELECT d.hadm_id, d.drop_na, k.n_peak_vals
    FROM work_dlab.na_drop2 d
    JOIN work_dlab.na_peak k ON k.hadm_id = d.hadm_id
    WHERE d.drop_na IS NOT NULL
) t
GROUP BY 1;

\echo '=== (2) Time ordering: is the peak indeed earlier than the discharge value ==='
SELECT count(*) AS n,
       sum(CASE WHEN gap_hours > 0 THEN 1 ELSE 0 END) AS n_peak_before,
       sum(CASE WHEN gap_hours <= 0 THEN 1 ELSE 0 END) AS n_violation,
       ROUND(100.0*sum(CASE WHEN gap_hours > 0 THEN 1 ELSE 0 END)/count(*), 2) AS pct_ok,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY gap_hours)::numeric, 1) AS p50_gap_h,
       ROUND(min(gap_hours)::numeric, 1) AS min_gap_h
FROM work_dlab.na_drop2 WHERE gap_hours IS NOT NULL;

\echo '=== (3)-A) Within 142-145: drop strata x mean peak (who drives the mortality direction) ==='
SELECT CASE WHEN drop_na IS NULL THEN 'missing'
            WHEN drop_na < 5  THEN 'a) <5'
            WHEN drop_na < 10 THEN 'b) 5-9'
            ELSE 'c) >=10' END AS drop_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct,
       ROUND(AVG(na_peak)::numeric,1) AS mean_peak,
       ROUND(AVG(na_dis)::numeric,1)  AS mean_dis
FROM work_dlab.na_drop2
WHERE band = '142-145'
GROUP BY 1 ORDER BY 1;

\echo '=== (3)-B) Within 142-145: stratify by peak instead and check mortality (should be monotone if peak drives it) ==='
SELECT CASE WHEN na_peak IS NULL THEN 'missing'
            WHEN na_peak < 142 THEN 'a) peak<142'
            WHEN na_peak <= 145 THEN 'b) peak 142-145'
            WHEN na_peak <= 150 THEN 'c) peak 146-150'
            ELSE 'd) peak>150' END AS peak_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct,
       ROUND(AVG(drop_na)::numeric,1) AS mean_drop
FROM work_dlab.na_drop2
WHERE band = '142-145'
GROUP BY 1 ORDER BY 1;

\echo '=== (3)-C) Cross-tab: peak x drop double stratification within 142-145 ==='
SELECT CASE WHEN na_peak < 146 THEN 'peak<=145' ELSE 'peak>145' END AS peak_grp,
       CASE WHEN drop_na IS NULL THEN 'missing'
            WHEN drop_na < 5 THEN '<5' ELSE '>=5' END AS drop_grp,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.na_drop2
WHERE band = '142-145'
GROUP BY 1,2 ORDER BY 1,2;

\echo '=== (4) Whole cohort: mortality by peak band alone (compare with the monotonicity of drop) ==='
SELECT CASE WHEN na_peak IS NULL THEN 'missing'
            WHEN na_peak < 136 THEN 'a) <136'
            WHEN na_peak < 142 THEN 'b) 136-141'
            WHEN na_peak <= 145 THEN 'c) 142-145'
            WHEN na_peak <= 150 THEN 'd) 146-150'
            ELSE 'e) >150' END AS peak_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.na_drop2 GROUP BY 1 ORDER BY 1;
