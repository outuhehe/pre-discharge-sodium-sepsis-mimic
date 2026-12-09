-- dlab_23_null_valuenum.sql
-- Purpose (B-20): how many sodium records carry text in value but a null valuenum, and whether the exposure is lost entirely
-- Discipline: no full-table row-by-row parsing; filter by itemid and time window first, then weigh

SET statement_timeout = '900s';

\echo '=== A) All 50983 records: four combinations of valuenum and value (whole database, 2008-2022) ==='
SELECT count(*)                                                AS n_rows,
       count(*) FILTER (WHERE valuenum IS NULL)                AS valuenum_null,
       count(*) FILTER (WHERE valuenum IS NULL AND value IS NULL)      AS both_null,
       count(*) FILTER (WHERE valuenum IS NULL AND value IS NOT NULL)  AS text_only,
       count(*) FILTER (WHERE valuenum IS NOT NULL)            AS has_number
FROM mimiciv_hosp.labevents
WHERE itemid = 50983;

\echo '=== B) Within the 24 h before discharge in cohort admissions: same four combinations (denominator: 50983 rows in window) ==='
SELECT count(*)                                                AS n_rows,
       count(*) FILTER (WHERE l.valuenum IS NULL)              AS valuenum_null,
       count(*) FILTER (WHERE l.valuenum IS NULL AND l.value IS NOT NULL) AS text_only,
       count(DISTINCT l.hadm_id) FILTER (WHERE l.valuenum IS NULL AND l.value IS NOT NULL) AS n_hadm_affected
FROM work_dlab.base b
JOIN mimiciv_hosp.labevents l ON l.hadm_id = b.hadm_id
WHERE l.itemid = 50983
  AND l.charttime >= b.dischtime - interval '24 hour'
  AND l.charttime <= b.dischtime;

\echo '=== C) Cohort admissions with text only and no numeric row (if >0, the exposure is lost for those cases) ==='
WITH win AS (
  SELECT b.hadm_id,
         count(*)                                        AS n_rows,
         count(*) FILTER (WHERE l.valuenum IS NOT NULL)   AS n_num
  FROM work_dlab.base b
  JOIN mimiciv_hosp.labevents l ON l.hadm_id = b.hadm_id
  WHERE l.itemid = 50983
    AND l.charttime >= b.dischtime - interval '24 hour'
    AND l.charttime <= b.dischtime
  GROUP BY b.hadm_id
)
SELECT count(*)                                              AS n_hadm_with_rows,
       count(*) FILTER (WHERE n_num = 0)                     AS n_hadm_text_only,
       count(*) FILTER (WHERE n_num > 0)                     AS n_hadm_with_number
FROM win;

\echo '=== D) What the text looks like: the first 20 distinct text_only values ==='
SELECT l.value, count(*) AS n
FROM work_dlab.base b
JOIN mimiciv_hosp.labevents l ON l.hadm_id = b.hadm_id
WHERE l.itemid = 50983
  AND l.valuenum IS NULL AND l.value IS NOT NULL
  AND l.charttime >= b.dischtime - interval '24 hour'
  AND l.charttime <= b.dischtime
GROUP BY l.value
ORDER BY n DESC
LIMIT 20;
