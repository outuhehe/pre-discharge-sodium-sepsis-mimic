-- dlab_02_feed2.sql
-- Purpose: check coverage of the v3.1 new lab feed (52xxx/53xxx) in the discharge window and decide whether a union is needed
SET statement_timeout = '900s';

DROP TABLE IF EXISTS work_dlab.dis_lab2;
CREATE TABLE work_dlab.dis_lab2 AS
SELECT DISTINCT ON (b.hadm_id, l.itemid)
       b.hadm_id, l.itemid, l.valuenum, l.valueuom, l.charttime
FROM work_dlab.base b
JOIN mimiciv_hosp.labevents l ON l.hadm_id = b.hadm_id
WHERE l.valuenum IS NOT NULL
  AND l.itemid IN (52546, 52647, 52623, 52535, 52500, 53085, 53086, 53089, 53093,
                   53084, 53188, 53164, 53189, 51755, 51756, 51640, 52024, 52434,
                   52455, 52442, 52022)
  AND l.charttime >= b.dischtime - interval '24 hour'
  AND l.charttime <= b.dischtime
ORDER BY b.hadm_id, l.itemid, l.charttime DESC, l.specimen_id DESC;

\echo '=== New feed itemid coverage ==='
SELECT itemid, max(valueuom) AS uom, count(*) AS n,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY valuenum)::numeric, 2) AS p50
FROM work_dlab.dis_lab2 GROUP BY itemid ORDER BY n DESC;

\echo '=== Key-metric coverage after union (denominator 75,766) ==='
SELECT 'creatinine' AS analyte,
       count(DISTINCT hadm_id) AS n_union
FROM (SELECT hadm_id FROM work_dlab.dis_lab WHERE itemid = 50912
      UNION SELECT hadm_id FROM work_dlab.dis_lab2 WHERE itemid IN (52546, 52024)) t
UNION ALL
SELECT 'sodium', count(DISTINCT hadm_id)
FROM (SELECT hadm_id FROM work_dlab.dis_lab WHERE itemid = 50983
      UNION SELECT hadm_id FROM work_dlab.dis_lab2 WHERE itemid IN (52623, 52455)) t
UNION ALL
SELECT 'wbc', count(DISTINCT hadm_id)
FROM (SELECT hadm_id FROM work_dlab.dis_lab WHERE itemid = 51301
      UNION SELECT hadm_id FROM work_dlab.dis_lab2 WHERE itemid IN (51755, 51756)) t
UNION ALL
SELECT 'lymph_pct', count(DISTINCT hadm_id)
FROM (SELECT hadm_id FROM work_dlab.dis_lab WHERE itemid = 51244
      UNION SELECT hadm_id FROM work_dlab.dis_lab2 WHERE itemid = 53188) t
UNION ALL
SELECT 'alp', count(DISTINCT hadm_id)
FROM (SELECT hadm_id FROM work_dlab.dis_lab WHERE itemid = 50863
      UNION SELECT hadm_id FROM work_dlab.dis_lab2 WHERE itemid = 53086) t;
