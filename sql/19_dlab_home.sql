-- dlab_09_home.sql
-- Purpose: sensitivity 1 (home discharge only) cells and main-contrast OR/CI; this was a blocker, so numbers come before scripting
-- Definitions: sepsis survivors discharged alive, not hospice, with sodium in the 24 h before discharge; home = discharge_location IN ('HOME','HOME HEALTH CARE')
-- Cells and crude OR only, no model (guardrail 7: definitions before analysis)
SET statement_timeout = '1800s';

DROP TABLE IF EXISTS work_dlab.t1_home;
CREATE TABLE work_dlab.t1_home AS
SELECT p.hadm_id,
       p.subject_id,
       p.death30,
       p.discharge_location,
       p.admittime,
       (p.discharge_location IN ('HOME','HOME HEALTH CARE')) AS is_home,
       CASE WHEN p.na < 136 THEN '<136'
            WHEN p.na < 139 THEN '136-138'
            WHEN p.na < 142 THEN '139-141'
            WHEN p.na <= 145 THEN '142-145'
            ELSE '>145' END AS band,
       ROW_NUMBER() OVER (PARTITION BY p.subject_id ORDER BY p.admittime, p.hadm_id) AS rn_subj
FROM work_dlab.panel p
WHERE p.sepsis3
  AND p.discharge_location <> 'HOSPICE'
  AND p.na IS NOT NULL;

CREATE INDEX ix_t1h_band ON work_dlab.t1_home (band);
CREATE INDEX ix_t1h_home ON work_dlab.t1_home (is_home);

\echo '=== 1) Discharge disposition distribution in this cohort (n / 30-day deaths) ==='
SELECT discharge_location,
       count(*) AS n,
       sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.t1_home
GROUP BY discharge_location
ORDER BY n DESC;

\echo '=== 2) Home vs non-home (totals and events) ==='
SELECT CASE WHEN is_home THEN 'home' ELSE 'non-home' END AS grp,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.t1_home GROUP BY 1 ORDER BY 1;

\echo '=== 3) Home subgroup: five-band cells + crude OR (hadm level, same definitions as the main table) ==='
WITH s AS (
  SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
  FROM work_dlab.t1_home WHERE is_home GROUP BY band
), ref AS (
  SELECT n AS n0, d AS d0 FROM s WHERE band = '139-141'
)
SELECT s.band,
       s.n::int AS n,
       s.d::int AS d30,
       ROUND(100.0 * s.d / s.n, 2) AS pct,
       ROUND(((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             - 1.96*sqrt(1/s.d + 1/(s.n-s.d) + 1/ref.d0 + 1/(ref.n0-ref.d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             + 1.96*sqrt(1/s.d + 1/(s.n-s.d) + 1/ref.d0 + 1/(ref.n0-ref.d0)))::numeric, 3) AS OR_hi
FROM s CROSS JOIN ref
ORDER BY s.band;

\echo '=== 4) Home subgroup: first admission per patient (same unit as the main analysis) ==='
WITH h AS (SELECT * FROM work_dlab.t1_home WHERE is_home AND rn_subj = 1),
     s AS (SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d FROM h GROUP BY band),
     ref AS (SELECT n AS n0, d AS d0 FROM s WHERE band = '139-141')
SELECT s.band, s.n::int AS n, s.d::int AS d30,
       ROUND(100.0*s.d/s.n, 2) AS pct,
       ROUND(((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             - 1.96*sqrt(1/s.d + 1/(s.n-s.d) + 1/ref.d0 + 1/(ref.n0-ref.d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             + 1.96*sqrt(1/s.d + 1/(s.n-s.d) + 1/ref.d0 + 1/(ref.n0-ref.d0)))::numeric, 3) AS OR_hi
FROM s CROSS JOIN ref ORDER BY s.band;

\echo '=== 5) Sensitivity main contrast: home 142-145 vs 139-141 (with event-count gate) ==='
WITH s AS (
  SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
  FROM work_dlab.t1_home WHERE is_home AND band IN ('139-141','142-145')
  GROUP BY band
), a AS (SELECT n AS n1, d AS d1 FROM s WHERE band='142-145'),
   b AS (SELECT n AS n0, d AS d0 FROM s WHERE band='139-141')
SELECT a.n1::int AS n_142_145, a.d1::int AS ev_142_145,
       b.n0::int AS n_139_141, b.d0::int AS ev_139_141,
       ROUND(((a.d1/(a.n1-a.d1))/(b.d0/(b.n0-b.d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((a.d1/(a.n1-a.d1))/(b.d0/(b.n0-b.d0)))
             - 1.96*sqrt(1/a.d1 + 1/(a.n1-a.d1) + 1/b.d0 + 1/(b.n0-b.d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((a.d1/(a.n1-a.d1))/(b.d0/(b.n0-b.d0)))
             + 1.96*sqrt(1/a.d1 + 1/(a.n1-a.d1) + 1/b.d0 + 1/(b.n0-b.d0)))::numeric, 3) AS OR_hi,
       CASE WHEN a.d1 >= 40 THEN 'pass (>=40): point estimate and CI reportable'
            ELSE 'fail (<40): point estimate only, flag as imprecise' END AS gate
FROM a CROSS JOIN b;

\echo '=== 6) Structure check: rows / patients / events ==='
SELECT count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject,
       sum(death30) AS d30,
       sum(CASE WHEN is_home THEN 1 ELSE 0 END) AS n_home_hadm,
       sum(CASE WHEN is_home THEN death30 ELSE 0 END) AS d30_home
FROM work_dlab.t1_home;
