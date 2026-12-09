-- dlab_05_final.sql
-- Purpose: cells for the lead question (BUN/Cr dissociation among sepsis survivors with normal creatinine) and the backup question (cholestatic ALP dissociation)
SET statement_timeout = '900s';

\echo '=== A) Sepsis survivors with discharge creatinine within the sex-specific ULN: BUN/Cr bands ==='
WITH t AS (
  SELECT p.*, d.valuenum AS bun_out
  FROM work_dlab.panel p
  JOIN work_dlab.dis_lab d ON d.hadm_id = p.hadm_id AND d.itemid = 51006
  WHERE p.sepsis3
    AND p.discharge_location <> 'HOSPICE'
    AND p.cr IS NOT NULL AND p.cr > 0 AND d.valuenum > 0
    AND ((p.gender = 'F' AND p.cr <= 1.1) OR (p.gender = 'M' AND p.cr <= 1.3))
)
SELECT CASE WHEN bun_out/cr < 15 THEN '1) <15'
            WHEN bun_out/cr < 20 THEN '2) 15-19'
            WHEN bun_out/cr < 25 THEN '3) 20-24'
            WHEN bun_out/cr < 30 THEN '4) 25-29'
            ELSE '5) >=30' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM t GROUP BY 1 ORDER BY 1;

\echo '=== B) Same population: BUN quintiles (is the effect driven by BUN after controlling creatinine) ==='
WITH t AS (
  SELECT p.hadm_id, p.death30, d.valuenum AS bun,
         -- hadm_id breaks ties at the quintile boundaries: without it, patients with
         -- equal BUN land in different bins on each run and the deaths per bin drift
         -- while the totals stay the same.
         ntile(5) OVER (ORDER BY d.valuenum, p.hadm_id) AS q
  FROM work_dlab.panel p
  JOIN work_dlab.dis_lab d ON d.hadm_id = p.hadm_id AND d.itemid = 51006
  WHERE p.sepsis3 AND p.discharge_location <> 'HOSPICE' AND p.cr IS NOT NULL AND p.cr > 0 AND d.valuenum > 0
    AND ((p.gender = 'F' AND p.cr <= 1.1) OR (p.gender = 'M' AND p.cr <= 1.3))
)
SELECT q, count(*) AS n, min(bun) AS bun_min, max(bun) AS bun_max,
       sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM t GROUP BY q ORDER BY q;

\echo '=== C) All ICU survivors: ALP elevated with normal ALT (cholestatic dissociation) ==='
SELECT CASE WHEN alp IS NULL OR alt IS NULL THEN 'missing'
            WHEN alp > 120 AND alt <= 40 THEN '1) ALP high + ALT normal'
            WHEN alp > 120 AND alt > 40 THEN '2) both high'
            WHEN alp <= 120 AND alt > 40 THEN '3) ALP normal + ALT high'
            ELSE '4) both normal' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel
WHERE discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== D) Age >= 80 subgroup: burden of abnormal discharge values ==='
SELECT n_abn, count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM (
  SELECT death30,
         (CASE WHEN na < 136 OR na > 145 THEN 1 ELSE 0 END)
       + (CASE WHEN cl < 98 OR cl > 107 THEN 1 ELSE 0 END)
       + (CASE WHEN hco3 < 22 OR hco3 > 29 THEN 1 ELSE 0 END)
       + (CASE WHEN cr > 1.2 THEN 1 ELSE 0 END)
       + (CASE WHEN wbc < 4 OR wbc > 11 THEN 1 ELSE 0 END)
       + (CASE WHEN plt < 150 OR plt > 400 THEN 1 ELSE 0 END)
       + (CASE WHEN hb < 12 THEN 1 ELSE 0 END) AS n_abn
  FROM work_dlab.panel
  WHERE discharge_location <> 'HOSPICE' AND anchor_age >= 80
    AND na IS NOT NULL AND cl IS NOT NULL AND hco3 IS NOT NULL
    AND cr IS NOT NULL AND wbc IS NOT NULL AND plt IS NOT NULL AND hb IS NOT NULL
) t GROUP BY n_abn ORDER BY n_abn;
