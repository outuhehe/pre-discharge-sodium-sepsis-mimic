-- 26_dlab_flow.sql
-- Purpose: stepwise cohort counts for the Figure 2 flow diagram (exclusions at each step)
SET statement_timeout = '600s';

\echo '=== Flow diagram steps ==='
WITH s1 AS (
  SELECT * FROM work_dlab.panel
),
s2 AS (
  SELECT * FROM s1 WHERE sepsis3
),
s3 AS (
  SELECT * FROM s2 WHERE discharge_location <> 'HOSPICE'
),
s4 AS (
  SELECT * FROM s3 WHERE na IS NOT NULL
),
s5 AS (
  SELECT * FROM (
    SELECT *, row_number() OVER (PARTITION BY subject_id ORDER BY admittime) AS rn
    FROM s4
  ) t WHERE rn = 1
)
SELECT '1 ICU admission (first stay per hadm)' AS step, count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject, sum(death30) AS d30 FROM s1
UNION ALL
SELECT '2 Sepsis (sepsis3)', count(*), count(DISTINCT subject_id), sum(death30) FROM s2
UNION ALL
SELECT '3 Hospice excluded', count(*), count(DISTINCT subject_id), sum(death30) FROM s3
UNION ALL
SELECT '4 With pre-discharge sodium', count(*), count(DISTINCT subject_id), sum(death30) FROM s4
UNION ALL
SELECT '5 First admission per patient (main cohort)', count(*), count(DISTINCT subject_id), sum(death30) FROM s5;

\echo '=== Exclusion counts ==='
SELECT (SELECT count(*) FROM work_dlab.panel) - (SELECT count(*) FROM work_dlab.panel WHERE sepsis3) AS excl_nonsepsis,
       (SELECT count(*) FROM work_dlab.panel WHERE sepsis3) - (SELECT count(*) FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE') AS excl_hospice,
       (SELECT count(*) FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE')
         - (SELECT count(*) FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE' AND na IS NOT NULL) AS excl_no_na,
       (SELECT count(*) FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE' AND na IS NOT NULL)
         - (SELECT count(*) FROM work_dlab.t1_pf) AS excl_repeat_hosp;
