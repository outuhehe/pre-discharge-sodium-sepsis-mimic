-- dlab_04_pop.sql
-- Purpose: 1) screen populations with high event rates; 2) time from last lab to discharge; 3) BUN/Cr; 4) discharge disposition strata
SET statement_timeout = '900s';

\echo '=== A) 30-day post-discharge mortality by candidate population (hospice excluded) ==='
SELECT 'all' AS pop, count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE'
UNION ALL
SELECT 'age>=80', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE' AND anchor_age >= 80
UNION ALL
SELECT 'icu_los>=3d', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE' AND los_icu >= 3
UNION ALL
SELECT 'hosp_los>=10d', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE' AND los_hosp >= 10
UNION ALL
SELECT 'sepsis3', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE' AND sepsis3
UNION ALL
SELECT 'sofa>=8', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location <> 'HOSPICE' AND sofa_max >= 8
UNION ALL
SELECT 'dispo=SNF/LTACH', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location IN ('SKILLED NURSING FACILITY','CHRONIC/LONG TERM ACUTE CARE')
UNION ALL
SELECT 'dispo=HOME+HHC', count(*), sum(death30), ROUND(100.0*sum(death30)/count(*),2)
FROM work_dlab.base WHERE discharge_location IN ('HOME','HOME HEALTH CARE');

\echo '=== B) Hours from the last pre-discharge creatinine to discharge (timing heterogeneity) ==='
SELECT CASE WHEN h IS NULL THEN 'missing'
            WHEN h <= 6 THEN '1) <=6h'
            WHEN h <= 24 THEN '2) 6-24h'
            WHEN h <= 48 THEN '3) 24-48h'
            WHEN h <= 72 THEN '4) 48-72h'
            ELSE '5) >72h' END AS gap_band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM (
  SELECT b.hadm_id, b.death30,
         EXTRACT(EPOCH FROM (b.dischtime - d.charttime))/3600.0 AS h
  FROM work_dlab.base b
  LEFT JOIN work_dlab.dis_lab d ON d.hadm_id = b.hadm_id AND d.itemid = 50912
) t
WHERE hadm_id IN (SELECT hadm_id FROM work_dlab.base WHERE discharge_location <> 'HOSPICE')
GROUP BY 1 ORDER BY 1;

\echo '=== C) Sepsis survivors: discharge BUN/Cr ratio bands ==='
SELECT CASE WHEN bun_out IS NULL OR cr IS NULL OR cr <= 0 THEN 'missing'
            WHEN bun_out/cr < 15 THEN '1) <15'
            WHEN bun_out/cr < 20 THEN '2) 15-19'
            WHEN bun_out/cr < 30 THEN '3) 20-29'
            ELSE '4) >=30' END AS bun_cr_band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM (
  SELECT p.*, (SELECT max(valuenum) FROM work_dlab.dis_lab d
               WHERE d.hadm_id = p.hadm_id AND d.itemid = 51006) AS bun_out
  FROM work_dlab.panel p
  WHERE p.sepsis3 AND p.discharge_location <> 'HOSPICE'
) t
GROUP BY 1 ORDER BY 1;
