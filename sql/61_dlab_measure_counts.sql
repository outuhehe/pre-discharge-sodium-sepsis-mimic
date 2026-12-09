-- dlab_24_measure_counts.sql
-- Purpose (C-10): per-admission measurement counts for each variable, for the supplementary table
-- Denominator: the analysis set, 18,467 (out/t1_pf_hadm.csv), not the full 75,766 cohort
-- Window: 24 h before discharge, identical to the main analysis window

SET statement_timeout = '900s';

DROP TABLE IF EXISTS work_dlab.pf_hadm;
CREATE TABLE work_dlab.pf_hadm (hadm_id bigint PRIMARY KEY);
\copy work_dlab.pf_hadm FROM 'out/t1_pf_hadm.csv' WITH CSV HEADER

DROP TABLE IF EXISTS work_dlab.meas_cnt;
CREATE TABLE work_dlab.meas_cnt AS
SELECT p.hadm_id, v.itemid, x.n_meas
FROM work_dlab.pf_hadm p
JOIN work_dlab.base b ON b.hadm_id = p.hadm_id
CROSS JOIN (VALUES (50983),(50912),(51222),(51006)) AS v(itemid)
CROSS JOIN LATERAL (
    SELECT count(*) AS n_meas
    FROM work_dlab.lab_hot l
    WHERE l.hadm_id = p.hadm_id
      AND l.itemid = v.itemid
      AND l.valuenum IS NOT NULL
      -- Same physiologic guards as dlab_01: cr 0<v<50, na 90-190, hb 2-25; otherwise this table will not reconcile with the 190/1,695 in the manuscript
      AND (v.itemid <> 50912 OR (l.valuenum > 0   AND l.valuenum < 50))
      AND (v.itemid <> 50983 OR (l.valuenum >= 90 AND l.valuenum <= 190))
      AND (v.itemid <> 51222 OR (l.valuenum >= 2  AND l.valuenum <= 25))
      AND l.charttime >= b.dischtime - interval '24 hour'
      AND l.charttime <= b.dischtime
) x
WHERE x.n_meas > 0;

CREATE INDEX ix_meas_cnt ON work_dlab.meas_cnt (itemid);

\echo '=== Per variable: total measurements, admissions with a measurement, median and IQR per admission, count distribution (denominator 18,467) ==='
WITH lbl AS (
  SELECT 50983 AS itemid, 'Sodium'     AS variable, 'mmol/L' AS uom UNION ALL
  SELECT 50912,           'Creatinine', 'mg/dL'  UNION ALL
  SELECT 51222,           'Haemoglobin','g/dL'   UNION ALL
  SELECT 51006,           'BUN',        'mg/dL'
)
SELECT lbl.variable,
       lbl.uom,
       COALESCE(sum(m.n_meas), 0)                                   AS n_meas_total,
       count(m.hadm_id)                                             AS n_hadm_ge1,
       ROUND(100.0 * count(m.hadm_id) / 18467, 1)                   AS pct_hadm,
       ROUND(percentile_cont(0.5)  WITHIN GROUP (ORDER BY m.n_meas)::numeric, 1) AS p50,
       ROUND(percentile_cont(0.25) WITHIN GROUP (ORDER BY m.n_meas)::numeric, 1) AS p25,
       ROUND(percentile_cont(0.75) WITHIN GROUP (ORDER BY m.n_meas)::numeric, 1) AS p75,
       max(m.n_meas)                                                AS max_meas,
       ROUND(100.0 * count(*) FILTER (WHERE m.n_meas = 1) / NULLIF(count(m.hadm_id),0), 1) AS pct_one,
       ROUND(100.0 * count(*) FILTER (WHERE m.n_meas = 2) / NULLIF(count(m.hadm_id),0), 1) AS pct_two,
       ROUND(100.0 * count(*) FILTER (WHERE m.n_meas >= 3) / NULLIF(count(m.hadm_id),0), 1) AS pct_three_plus
FROM lbl
LEFT JOIN work_dlab.meas_cnt m ON m.itemid = lbl.itemid
GROUP BY lbl.variable, lbl.uom, lbl.itemid
ORDER BY lbl.itemid;

\echo '=== Admissions with all four labs measured (same time point, no repeat measurement) ==='
SELECT count(*) AS n_hadm_all_four
FROM (
  SELECT hadm_id FROM work_dlab.meas_cnt GROUP BY hadm_id HAVING count(DISTINCT itemid) = 4
) t;

\echo '=== Proportion with a single measurement (four variables combined) ==='
SELECT ROUND(100.0 * count(*) FILTER (WHERE n_meas = 1) / count(*), 1) AS pct_single_overall,
       count(*) AS n_adm_var_rows
FROM work_dlab.meas_cnt;