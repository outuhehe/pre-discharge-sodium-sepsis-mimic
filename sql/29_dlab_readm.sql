-- ============================================================
-- dlab_19_readm.sql -- 30-day readmission and the composite endpoint
-- Definitions:
--   population = work_dlab.t1_pf_v3 (18,467; first sepsis admission per patient, discharged alive, not hospice)
--   readmission = a new admittime for the same subject_id within 30 days after this dischtime
--   time origin = dischtime (same as the main outcome)
--   composite = 30-day death or 30-day readmission, whichever comes first
-- ============================================================
\set ON_ERROR_STOP on

DROP TABLE IF EXISTS work_dlab.t1_readm;

CREATE TABLE work_dlab.t1_readm AS
WITH idx AS (
  SELECT hadm_id, subject_id, dischtime, death30
  FROM work_dlab.t1_pf_v3
),
nx AS (
  SELECT i.hadm_id,
         i.subject_id,
         i.dischtime,
         i.death30,
         MIN(a2.admittime) AS readm_time
  FROM idx i
  LEFT JOIN mimiciv_hosp.admissions a2
         ON a2.subject_id = i.subject_id
        AND a2.admittime > i.dischtime
        AND a2.admittime <= i.dischtime + INTERVAL '30 day'
  GROUP BY i.hadm_id, i.subject_id, i.dischtime, i.death30
)
SELECT hadm_id,
       subject_id,
       dischtime,
       death30,
       readm_time,
       CASE WHEN readm_time IS NULL THEN 0 ELSE 1 END AS readm30,
       EXTRACT(EPOCH FROM (readm_time - dischtime)) / 86400.0 AS readm_days,
       CASE WHEN death30 = 1 OR readm_time IS NOT NULL THEN 1 ELSE 0 END AS comp30
FROM nx;

CREATE INDEX ON work_dlab.t1_readm (hadm_id);

\echo '=== 1. Rows and events ==='
SELECT count(*) AS n,
       sum(readm30) AS readm30,
       sum(death30) AS death30,
       sum(comp30) AS comp30
FROM work_dlab.t1_readm;

\echo '=== 2. By band: readmission and composite rates ==='
SELECT band,
       count(*) n,
       sum(r.readm30) readm, round(100.0*avg(r.readm30),2) readm_pct,
       sum(r.death30) dth,   round(100.0*avg(r.death30),2) dth_pct,
       sum(r.comp30) comp,   round(100.0*avg(r.comp30),2) comp_pct
FROM work_dlab.t1_readm r
JOIN work_dlab.t1_pf_v3 p USING (hadm_id)
GROUP BY band
ORDER BY band;

\echo '=== 3. Logical consistency: readmission after death ==='
SELECT count(*) FILTER (WHERE death30 = 1 AND readm30 = 1) AS dead_and_readm,
       count(*) FILTER (WHERE readm_days < 0) AS neg_days,
       min(readm_days) AS min_days, max(readm_days) AS max_days
FROM work_dlab.t1_readm;

\echo '=== 4. Distribution of time to readmission ==='
SELECT width_bucket(readm_days, 0, 30, 6) AS bucket,
       count(*) n, min(readm_days) mn, max(readm_days) mx
FROM work_dlab.t1_readm
WHERE readm30 = 1
GROUP BY bucket ORDER BY bucket;

\echo '=== 5. Discharge disposition x readmission (structural difference check) ==='
SELECT discharge_location,
       count(*) n,
       sum(readm30) readm,
       round(100.0*avg(readm30),2) readm_pct
FROM work_dlab.t1_readm r
JOIN work_dlab.t1_pf_v3 p USING (hadm_id)
GROUP BY discharge_location
ORDER BY n DESC;
