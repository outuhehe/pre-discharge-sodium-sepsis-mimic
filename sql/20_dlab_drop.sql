-- dlab_10_drop.sql
-- Purpose: can the parallel probe (in-hospital peak sodium minus sodium in the 24 h before discharge, i.e. the drop) enter the main text
-- Definition fixed in advance: peak = max(valuenum) itemid 50983 over [admittime, dischtime - 24h), disjoint from the discharge window
-- Three things only: distribution, missingness, Spearman against the discharge value; crude rates are shown for judgment, no conclusions
SET statement_timeout = '1800s';

\echo '=== 0) itemid check (label and unit of 50983) ==='
SELECT itemid, label, fluid, category
FROM mimiciv_hosp.d_labitems
WHERE itemid IN (50983, 50824)
ORDER BY itemid;

DROP TABLE IF EXISTS work_dlab.na_peak;
CREATE TABLE work_dlab.na_peak AS
SELECT p.hadm_id, x.na_peak, x.n_peak_vals
FROM work_dlab.panel p
CROSS JOIN LATERAL (
    SELECT max(l.valuenum) AS na_peak,
           count(*)        AS n_peak_vals
    FROM work_dlab.lab_hot l
    WHERE l.hadm_id = p.hadm_id
      AND l.itemid = 50983
      AND l.valuenum IS NOT NULL
      AND l.charttime >= p.admittime
      AND l.charttime <  p.dischtime - interval '24 hour'
) x
WHERE p.sepsis3
  AND p.discharge_location <> 'HOSPICE'
  AND x.n_peak_vals > 0;

CREATE INDEX ix_napeak ON work_dlab.na_peak (hadm_id);

DROP TABLE IF EXISTS work_dlab.na_drop;
CREATE TABLE work_dlab.na_drop AS
SELECT p.hadm_id, p.subject_id, p.death30, p.na AS na_dis,
       k.na_peak,
       ROUND((k.na_peak - p.na)::numeric, 1) AS drop_na
FROM work_dlab.panel p
LEFT JOIN work_dlab.na_peak k ON k.hadm_id = p.hadm_id
WHERE p.sepsis3
  AND p.discharge_location <> 'HOSPICE'
  AND p.na IS NOT NULL;

CREATE INDEX ix_nadrop_hadm ON work_dlab.na_drop (hadm_id);

\echo '=== 1) Availability and missingness (denominator: sepsis, not hospice, with discharge sodium) ==='
SELECT count(*) AS n_all,
       count(na_peak) AS n_peak_ok,
       ROUND(100.0*count(na_peak)/count(*), 2) AS pct_peak_ok,
       ROUND(100.0*(count(*)-count(na_peak))/count(*), 2) AS pct_missing_peak
FROM work_dlab.na_drop;

\echo '=== 2) Drop distribution (drop = peak - discharge, positive means a fall) ==='
SELECT ROUND(min(drop_na)::numeric,1) AS min,
       ROUND(percentile_cont(0.05) WITHIN GROUP (ORDER BY drop_na)::numeric,1) AS p5,
       ROUND(percentile_cont(0.25) WITHIN GROUP (ORDER BY drop_na)::numeric,1) AS p25,
       ROUND(percentile_cont(0.50) WITHIN GROUP (ORDER BY drop_na)::numeric,1) AS p50,
       ROUND(percentile_cont(0.75) WITHIN GROUP (ORDER BY drop_na)::numeric,1) AS p75,
       ROUND(percentile_cont(0.95) WITHIN GROUP (ORDER BY drop_na)::numeric,1) AS p95,
       ROUND(max(drop_na)::numeric,1) AS max,
       ROUND(avg(drop_na)::numeric,1) AS mean
FROM work_dlab.na_drop WHERE drop_na IS NOT NULL;

\echo '=== 3) Distribution of discharge sodium vs peak ==='
SELECT ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY na_dis)::numeric,1) AS p50_dis,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY na_peak)::numeric,1) AS p50_peak,
       ROUND(percentile_cont(0.9) WITHIN GROUP (ORDER BY na_peak)::numeric,1) AS p90_peak
FROM work_dlab.na_drop WHERE na_peak IS NOT NULL;

\echo '=== 4) Spearman between drop and the discharge value (threshold |r|<0.8) ==='
WITH d AS (SELECT drop_na, na_dis FROM work_dlab.na_drop WHERE drop_na IS NOT NULL),
     r AS (SELECT rank() OVER (ORDER BY drop_na) AS rd,
                  rank() OVER (ORDER BY na_dis)  AS rn
           FROM d)
SELECT ROUND(corr(rd, rn)::numeric, 3) AS spearman_r,
       count(*) AS n,
       CASE WHEN abs(corr(rd, rn)) < 0.8 THEN 'pass: <0.8, not a shadow of the discharge value'
            ELSE 'fail: >=0.8, only a shadow of the discharge value' END AS gate
FROM r;

\echo '=== 5) Descriptive crude rates: drop band x 30-day death (signal only, no conclusion) ==='
SELECT CASE WHEN drop_na IS NULL THEN 'missing'
            WHEN drop_na < 0  THEN '1) <0 (rise)'
            WHEN drop_na < 5  THEN '2) 0-4'
            WHEN drop_na < 10 THEN '3) 5-9'
            WHEN drop_na < 15 THEN '4) 10-14'
            ELSE '5) >=15' END AS drop_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*), 2) AS pct
FROM work_dlab.na_drop
GROUP BY 1 ORDER BY 1;

\echo '=== 6) Cross-tab with the main exposure: drop band x 142-145 ==='
SELECT CASE WHEN na_dis < 136 THEN '<136'
            WHEN na_dis < 139 THEN '136-138'
            WHEN na_dis < 142 THEN '139-141'
            WHEN na_dis <= 145 THEN '142-145'
            ELSE '>145' END AS band,
       CASE WHEN drop_na IS NULL THEN 'missing'
            WHEN drop_na < 5 THEN 'a) <5'
            WHEN drop_na < 10 THEN 'b) 5-9'
            ELSE 'c) >=10' END AS drop_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*), 2) AS pct
FROM work_dlab.na_drop
GROUP BY 1,2 ORDER BY 1,2;
