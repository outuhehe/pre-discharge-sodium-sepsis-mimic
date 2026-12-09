-- 31_dlab_flow.sql
-- Purpose: v6 flow diagram, adding the in-hospital death exclusion step (response to P1-4)
SET statement_timeout = '600s';

\echo '=== Flow diagram v6 (steps 0-5) ==='
SELECT '0 Adult first ICU admission' AS step,
       count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject,
       0 AS d30
FROM (
  SELECT s.hadm_id, a.subject_id
  FROM (SELECT hadm_id,
               ROW_NUMBER() OVER (PARTITION BY hadm_id ORDER BY intime) AS rn
        FROM mimiciv_icu.icustays) s
  JOIN mimiciv_hosp.admissions a ON a.hadm_id = s.hadm_id
  JOIN mimiciv_hosp.patients p   ON p.subject_id = a.subject_id
  WHERE s.rn = 1 AND p.anchor_age >= 18
) z
UNION ALL
SELECT '1 Discharged alive',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel
UNION ALL
SELECT '2 Sepsis (sepsis3)',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel WHERE sepsis3
UNION ALL
SELECT '3 Hospice excluded',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE'
UNION ALL
SELECT '4 With pre-discharge sodium',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE' AND na IS NOT NULL
UNION ALL
SELECT '5 First admission per patient (main cohort)',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.t1_pf
UNION ALL
SELECT '6 Complete covariates (analysis sample)',
       count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.t1_pf WHERE cr IS NOT NULL AND hb IS NOT NULL;

\echo '=== Complete-case closure check (6 = 5 - missing) ==='
SELECT (SELECT count(*) FROM (
          SELECT s.hadm_id FROM (SELECT hadm_id,
                   ROW_NUMBER() OVER (PARTITION BY hadm_id ORDER BY intime) AS rn
            FROM mimiciv_icu.icustays) s
          JOIN mimiciv_hosp.admissions a ON a.hadm_id = s.hadm_id
          JOIN mimiciv_hosp.patients p   ON p.subject_id = a.subject_id
          WHERE s.rn = 1 AND p.anchor_age >= 18) z)
       - (SELECT count(*) FROM work_dlab.panel) AS excl_inhospital_death;

-- Complete-case branch: only cr and hb are missing; the other 10 covariates have no missing values in this cohort (verified in B29).
-- Per-column missingness must be printed, not just the total; 1,773 = 190(cr) + 1,695(hb) minus the overlap.
SELECT count(*) AS n_all,
       count(*) FILTER (WHERE cr IS NOT NULL AND hb IS NOT NULL) AS n_complete,
       count(*) FILTER (WHERE cr IS NULL AND hb IS NULL)     AS n_both_missing,
       count(*) FILTER (WHERE cr IS NULL AND hb IS NOT NULL) AS n_cr_missing,
       count(*) FILTER (WHERE cr IS NOT NULL AND hb IS NULL) AS n_hb_missing,
       sum(death30) FILTER (WHERE cr IS NOT NULL AND hb IS NOT NULL) AS d_complete,
       round(100.0 * count(*) FILTER (WHERE cr IS NULL OR hb IS NULL) / count(*), 2) AS pct_lost
FROM work_dlab.t1_pf;
