-- dlab_08_sodium_locked.sql
-- Definitions locked by the user: main cohort = sepsis survivors discharged alive (hospice excluded); main exposure 142-145 vs 139-141; >145 reported separately
-- Association only: cells and crude OR, no model, no discrimination
SET statement_timeout = '900s';

DROP TABLE IF EXISTS work_dlab.t1_groups;
CREATE TABLE work_dlab.t1_groups AS
SELECT hadm_id, subject_id, death30,
       CASE WHEN na < 136 THEN '<136'
            WHEN na < 139 THEN '136-138'
            WHEN na < 142 THEN '139-141'
            WHEN na <= 145 THEN '142-145'
            ELSE '>145' END AS band
FROM work_dlab.panel
WHERE sepsis3
  AND discharge_location <> 'HOSPICE'
  AND na IS NOT NULL;

CREATE INDEX ix_t1_band ON work_dlab.t1_groups (band);

\echo '=== 1) Cell counts (crude rates and crude OR, reference 139-141, unadjusted) ==='
WITH s AS (
  SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d FROM work_dlab.t1_groups GROUP BY band
), ref AS (
  SELECT n AS n0, d AS d0 FROM s WHERE band = '139-141'
)
SELECT s.band,
       s.n::int AS n,
       s.d::int AS d30,
       ROUND(100.0 * s.d / s.n, 2) AS pct,
       ROUND(((s.d / (s.n - s.d)) / (ref.d0 / (ref.n0 - ref.d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((s.d / (s.n - s.d)) / (ref.d0 / (ref.n0 - ref.d0)))
                 - 1.96 * sqrt(1/s.d + 1/(s.n - s.d) + 1/ref.d0 + 1/(ref.n0 - ref.d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((s.d / (s.n - s.d)) / (ref.d0 / (ref.n0 - ref.d0)))
                 + 1.96 * sqrt(1/s.d + 1/(s.n - s.d) + 1/ref.d0 + 1/(ref.n0 - ref.d0)))::numeric, 3) AS OR_hi
FROM s CROSS JOIN ref
ORDER BY s.band;

\echo '=== 2) Event count check in the smallest exposure cell ==='
SELECT band, sum(death30)::int AS events,
       CASE WHEN sum(death30) >= 200 THEN 'pass (>=200)'
            WHEN sum(death30) >= 100 THEN 'B (100-199)'
            ELSE 'C (<100)' END AS gate
FROM work_dlab.t1_groups
WHERE band IN ('142-145', '>145')
GROUP BY band ORDER BY band;

\echo '=== 3) Merged exposure (>=142, sensitivity only, not the main exposure) ==='
SELECT CASE WHEN band IN ('142-145', '>145') THEN '>=142' ELSE band END AS band2,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.t1_groups
WHERE band IN ('139-141', '142-145', '>145')
GROUP BY 1 ORDER BY 1;

\echo '=== 4) Cohort structure: patients and repeat admissions ==='
-- Subquery aggregates by subject_id, so rows = patients; n_hadm must use sum(k), never count(*)
SELECT sum(k)                                   AS n_hadm,
       count(*)                                 AS n_subject,
       sum(CASE WHEN k > 1 THEN 1 ELSE 0 END)   AS n_subject_multi_hadm,
       max(k)                                   AS max_hadm_per_subject,
       CASE WHEN sum(k) = 22197 AND count(*) = 18467 THEN 'PASS' ELSE 'FAIL' END AS assert_all
FROM (SELECT subject_id, count(*) AS k FROM work_dlab.t1_groups GROUP BY subject_id) t;

\echo '=== 5) Baseline comparison of patients with vs without discharge sodium (informative missingness check) ==='
SELECT CASE WHEN na IS NULL THEN 'no discharge sodium' ELSE 'measured' END AS grp,
       count(*) AS n,
       ROUND(AVG(anchor_age)::numeric,1) AS age,
       ROUND(100.0*AVG(CASE WHEN gender='M' THEN 1 ELSE 0 END),1) AS pct_male,
       ROUND(AVG(sofa_max)::numeric,1) AS sofa,
       ROUND(AVG(los_hosp)::numeric,1) AS los_hosp,
       sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct_d30,
       ROUND(100.0*AVG(CASE WHEN discharge_location IN ('HOME','HOME HEALTH CARE') THEN 1 ELSE 0 END),1) AS pct_home
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1;
