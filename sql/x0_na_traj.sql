-- dlab_60_na_traj.sql
-- Purpose: build ICU first-96h sodium trajectory (first vs last value, delta) for the analytic cohort
-- Definitions: itemid 50983 (serum chemistry sodium), physiologic guard 90-190, window [intime, intime+96h] closed both ends
-- This step only builds tables and counts cells; no effect estimation
SET statement_timeout = '1800s';

DROP TABLE IF EXISTS work_dlab.na_all;
CREATE TABLE work_dlab.na_all AS
SELECT l.hadm_id, l.charttime, l.specimen_id, l.valuenum
FROM mimiciv_hosp.labevents l
WHERE l.itemid = 50983
  AND l.valuenum >= 90 AND l.valuenum <= 190
  AND l.hadm_id IS NOT NULL;

CREATE INDEX ix_na_all_hadm ON work_dlab.na_all (hadm_id, charttime);

\echo '=== 0) na_all rows ==='
SELECT count(*) AS n_rows, count(DISTINCT hadm_id) AS n_hadm FROM work_dlab.na_all;

DROP TABLE IF EXISTS work_dlab.na96;
CREATE TABLE work_dlab.na96 AS
WITH w AS (
    SELECT b.hadm_id, l.charttime, l.specimen_id, l.valuenum
    FROM work_dlab.base b
    JOIN mimiciv_icu.icustays i ON i.stay_id = b.stay_id
    JOIN work_dlab.na_all l ON l.hadm_id = b.hadm_id
    WHERE l.charttime >= i.intime
      AND l.charttime <= i.intime + interval '96 hour'
)
SELECT hadm_id,
       count(*) AS n_meas,
       (array_agg(valuenum ORDER BY charttime, specimen_id))[1] AS first_na,
       (array_agg(valuenum ORDER BY charttime DESC, specimen_id DESC))[1] AS last_na,
       min(charttime) AS first_t,
       max(charttime) AS last_t,
       round((EXTRACT(EPOCH FROM (max(charttime) - min(charttime))) / 3600.0)::numeric, 1) AS span_h,
       round((((array_agg(valuenum ORDER BY charttime DESC, specimen_id DESC))[1]
               - (array_agg(valuenum ORDER BY charttime, specimen_id))[1]))::numeric, 1) AS delta_na
FROM w
GROUP BY hadm_id;

CREATE INDEX ix_na96_hadm ON work_dlab.na96 (hadm_id);

\echo '=== 1) Coverage of first-96h sodium in the analytic cohort (sepsis, non-hospice, discharge na present) ==='
SELECT CASE WHEN t.hadm_id IS NULL THEN 'no 96h sodium'
            WHEN t.n_meas = 1 THEN '1 measurement only'
            WHEN t.n_meas = 2 THEN '2 measurements'
            ELSE '>=3 measurements' END AS grp,
       count(*) AS n,
       sum(g.death30) AS d30,
       round(100.0 * sum(g.death30) / count(*), 2) AS pct
FROM work_dlab.t1_groups g
LEFT JOIN work_dlab.na96 t ON t.hadm_id = g.hadm_id
GROUP BY 1 ORDER BY 1;

\echo '=== 2) Trajectory spread (delta = last - first within 96h) ==='
SELECT count(*) AS n,
       round(percentile_cont(0.25) WITHIN GROUP (ORDER BY delta_na)::numeric, 1) AS p25,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY delta_na)::numeric, 1) AS p50,
       round(percentile_cont(0.75) WITHIN GROUP (ORDER BY delta_na)::numeric, 1) AS p75,
       round(min(delta_na)::numeric, 1) AS mn,
       round(max(delta_na)::numeric, 1) AS mx,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY span_h)::numeric, 1) AS span_p50
FROM work_dlab.na96 t
WHERE t.hadm_id IN (SELECT hadm_id FROM work_dlab.t1_groups);

\echo '=== 3) 3-level trajectory x 3-level discharge band: n and events ==='
WITH j AS (
  SELECT g.hadm_id, g.death30, g.band,
         CASE WHEN t.delta_na >= 2 THEN '1 rising'
              WHEN t.delta_na <= -2 THEN '3 falling'
              WHEN t.delta_na IS NULL THEN '4 missing'
              ELSE '2 stable' END AS traj,
         CASE WHEN g.band IN ('142-145') THEN '142-145'
              WHEN g.band IN ('139-141') THEN '139-141'
              ELSE 'other' END AS band3
  FROM work_dlab.t1_groups g
  LEFT JOIN work_dlab.na96 t ON t.hadm_id = g.hadm_id
)
SELECT traj, band3, count(*) AS n, sum(death30) AS d30,
       round(100.0 * sum(death30) / count(*), 2) AS pct
FROM j GROUP BY traj, band3 ORDER BY traj, band3;

\echo '=== 4) Trajectory marginal (for sanity) ==='
WITH j AS (
  SELECT g.death30,
         CASE WHEN t.delta_na >= 2 THEN '1 rising'
              WHEN t.delta_na <= -2 THEN '3 falling'
              WHEN t.delta_na IS NULL THEN '4 missing'
              ELSE '2 stable' END AS traj
  FROM work_dlab.t1_groups g LEFT JOIN work_dlab.na96 t ON t.hadm_id = g.hadm_id
)
SELECT traj, count(*) AS n, sum(death30) AS d30, round(100.0*sum(death30)/count(*),2) AS pct
FROM j GROUP BY traj ORDER BY traj;

-- Export the per-admission trajectory table. R/x1_na_traj.R and R/x2_na_traj_sens.R read
-- out/na96_traj.csv; before B69 no script wrote that file, so the pair could not run from a
-- clean checkout. Run this file from the project root so the relative out/ path resolves.
\echo '=== 5) Export out/na96_traj.csv ==='
\copy (SELECT hadm_id, n_meas, first_na, last_na, delta_na, span_h FROM work_dlab.na96 ORDER BY hadm_id) TO 'out/na96_traj.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
