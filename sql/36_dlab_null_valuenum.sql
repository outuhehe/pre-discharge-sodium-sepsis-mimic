-- dlab_23_null_valuenum.sql
-- Purpose (B-20): how many sodium records carry text in value but a null valuenum, and whether the exposure is lost entirely
-- Discipline: filter by itemid and time window once, materialize the cohort window, then weigh

SET statement_timeout = '900s';

DROP TABLE IF EXISTS pg_temp.na_win;
CREATE TEMP TABLE pg_temp.na_win AS
SELECT b.hadm_id, x.valuenum, x.value
FROM work_dlab.base b
CROSS JOIN LATERAL (
    SELECT l.valuenum, l.value
    FROM work_dlab.lab_hot l
    WHERE l.hadm_id = b.hadm_id
      AND l.itemid = 50983
      AND l.charttime >= b.dischtime - interval '24 hour'
      AND l.charttime <= b.dischtime
) x;

CREATE INDEX ON pg_temp.na_win (hadm_id);
ANALYZE pg_temp.na_win;

\echo '=== A) All 50983 records: four combinations of valuenum and value (whole database, 2008-2022) ==='
SELECT count(*)                                                AS n_rows,
       count(*) FILTER (WHERE valuenum IS NULL)                AS valuenum_null,
       count(*) FILTER (WHERE valuenum IS NULL AND value IS NULL)      AS both_null,
       count(*) FILTER (WHERE valuenum IS NULL AND value IS NOT NULL)  AS text_only,
       count(*) FILTER (WHERE valuenum IS NOT NULL)            AS has_number
FROM work_dlab.lab_hot
WHERE itemid = 50983;

\echo '=== B) Within the 24 h before discharge in cohort admissions: same four combinations (denominator: 50983 rows in window) ==='
SELECT count(*)                                                AS n_rows,
       count(*) FILTER (WHERE valuenum IS NULL)                AS valuenum_null,
       count(*) FILTER (WHERE valuenum IS NULL AND value IS NOT NULL) AS text_only,
       count(DISTINCT hadm_id) FILTER (WHERE valuenum IS NULL AND value IS NOT NULL) AS n_hadm_affected
FROM pg_temp.na_win;

\echo '=== C) Cohort admissions with text only and no numeric row (if >0, the exposure is lost for those cases) ==='
WITH win AS (
  SELECT hadm_id,
         count(*)                                        AS n_rows,
         count(*) FILTER (WHERE valuenum IS NOT NULL)     AS n_num
  FROM pg_temp.na_win
  GROUP BY hadm_id
)
SELECT count(*)                                              AS n_hadm_with_rows,
       count(*) FILTER (WHERE n_num = 0)                     AS n_hadm_text_only,
       count(*) FILTER (WHERE n_num > 0)                     AS n_hadm_with_number
FROM win;

\echo '=== D) What the text looks like: the first 20 distinct text_only values ==='
SELECT value, count(*) AS n
FROM pg_temp.na_win
WHERE valuenum IS NULL AND value IS NOT NULL
GROUP BY value
ORDER BY n DESC
LIMIT 20;