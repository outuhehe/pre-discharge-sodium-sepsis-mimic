-- dlab_03_panel.sql
-- Purpose: assemble the patient-level panel and count cells only (N and events in exposed vs reference), no effect estimation (guardrail 7)
SET statement_timeout = '900s';

DROP TABLE IF EXISTS work_dlab.adm_lab;
CREATE TABLE work_dlab.adm_lab AS
SELECT DISTINCT ON (b.hadm_id, v.itemid)
       b.hadm_id, v.itemid, l.valuenum, l.charttime
FROM work_dlab.base b
CROSS JOIN (VALUES (51222),(50912),(51301)) AS v(itemid)
JOIN work_dlab.lab_hot l
  ON l.hadm_id = b.hadm_id
 AND l.itemid = v.itemid
WHERE l.valuenum IS NOT NULL
  -- A-01 physiologic guard (same rule as dlab_01, 2026-12-07): out-of-range values set to missing, patients kept.
  --   adm_cr: 0 < v < 50 mg/dL. This table had four zero values; adm_cr previously took 0 as-is; adm_cr now has no downstream user.
  --   adm_hb: 2-25 g/dL (observed 2.1-21, nothing caught); adm_wbc: 0 < v < 500 (observed 0.1-572.5, upper bound is guard only).
  AND (v.itemid <> 50912 OR (l.valuenum > 0   AND l.valuenum < 50))
  AND (v.itemid <> 51222 OR (l.valuenum >= 2  AND l.valuenum <= 25))
  AND (v.itemid <> 51301 OR (l.valuenum > 0   AND l.valuenum < 500))
  AND l.charttime >= b.admittime
  AND l.charttime <= b.admittime + interval '24 hour'
ORDER BY b.hadm_id, v.itemid, l.charttime, l.specimen_id;

DROP TABLE IF EXISTS work_dlab.panel;
CREATE TABLE work_dlab.panel AS
WITH dis AS (
    SELECT hadm_id,
           max(CASE WHEN itemid = 50983 THEN valuenum END) AS na,
           max(CASE WHEN itemid = 50902 THEN valuenum END) AS cl,
           max(CASE WHEN itemid = 50882 THEN valuenum END) AS hco3,
           max(CASE WHEN itemid = 50868 THEN valuenum END) AS ag,
           max(CASE WHEN itemid = 50912 THEN valuenum END) AS cr,
           max(CASE WHEN itemid = 51301 THEN valuenum END) AS wbc,
           max(CASE WHEN itemid = 51265 THEN valuenum END) AS plt,
           max(CASE WHEN itemid = 51222 THEN valuenum END) AS hb,
           max(CASE WHEN itemid = 50893 THEN valuenum END) AS ca,
           max(CASE WHEN itemid = 50862 THEN valuenum END) AS alb,
           max(CASE WHEN itemid = 50861 THEN valuenum END) AS alt,
           max(CASE WHEN itemid = 50863 THEN valuenum END) AS alp,
           max(CASE WHEN itemid = 50885 THEN valuenum END) AS bili,
           max(CASE WHEN itemid = 51006 THEN valuenum END) AS bun
    FROM work_dlab.dis_lab GROUP BY hadm_id
),
adm AS (
    SELECT hadm_id,
           max(CASE WHEN itemid = 51222 THEN valuenum END) AS adm_hb,
           max(CASE WHEN itemid = 50912 THEN valuenum END) AS adm_cr,
           max(CASE WHEN itemid = 51301 THEN valuenum END) AS adm_wbc
    FROM work_dlab.adm_lab GROUP BY hadm_id
)
SELECT b.*, d.na, d.cl, d.hco3, d.ag, d.cr, d.wbc, d.plt, d.hb, d.ca, d.alb, d.alt, d.alp, d.bili,
       d.bun, a.adm_hb, a.adm_cr, a.adm_wbc
FROM work_dlab.base b
LEFT JOIN dis d ON d.hadm_id = b.hadm_id
LEFT JOIN adm a ON a.hadm_id = b.hadm_id;

CREATE INDEX ix_dlab_panel_hadm ON work_dlab.panel (hadm_id);

\echo '=== A) Sepsis survivors: discharge AG band (with and without hospice) ==='
SELECT CASE WHEN ag IS NULL THEN 'missing'
            WHEN ag < 12 THEN '1) <12'
            WHEN ag < 16 THEN '2) 12-15'
            WHEN ag < 20 THEN '3) 16-19'
            ELSE '4) >=20' END AS ag_band,
       count(*) AS n,
       sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== B) Sepsis survivors without AKI: discharge creatinine banded by sex-specific ULN ==='
SELECT CASE WHEN cr IS NULL THEN 'missing'
            WHEN (gender = 'F' AND cr < 0.8) OR (gender = 'M' AND cr < 0.9) THEN '1) low-normal'
            WHEN (gender = 'F' AND cr < 1.1) OR (gender = 'M' AND cr < 1.3) THEN '2) upper-normal'
            ELSE '3) above ULN' END AS cr_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.panel
WHERE sepsis3 AND aki_max = 0 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== C) All ICU survivors: discharge hemoglobin drop from first admission value ==='
SELECT CASE WHEN hb IS NULL OR adm_hb IS NULL OR adm_hb <= 0 THEN 'missing'
            WHEN 1 - hb / adm_hb >= 0.30 THEN '1) drop>=30%'
            WHEN 1 - hb / adm_hb >= 0.20 THEN '2) drop20-29%'
            WHEN 1 - hb / adm_hb >= 0.10 THEN '3) drop10-19%'
            ELSE '4) drop<10%' END AS hb_drop_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.panel
WHERE discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== D) Sepsis survivors: discharge WBC already normal (<11) but platelets <150 ==='
SELECT CASE WHEN wbc IS NULL OR plt IS NULL THEN 'missing'
            WHEN wbc < 11 AND plt < 150 THEN '1) WBC normal+PLT low'
            WHEN wbc < 11 AND plt >= 150 THEN '2) both normal'
            WHEN wbc >= 11 AND plt < 150 THEN '3) both high/low'
            ELSE '4) WBC high+PLT normal' END AS disc_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== E) All ICU survivors: discharge ALP groups (coverage only 12%) ==='
SELECT CASE WHEN alp IS NULL THEN 'missing'
            WHEN alp <= 120 THEN '1) <=120'
            WHEN alp <= 250 THEN '2) 121-250'
            ELSE '3) >250' END AS alp_band,
       count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.panel
WHERE discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== F) Abnormal burden: at least 3 discharge values out of reference range ==='
SELECT n_abn, count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM (
  SELECT hadm_id, death30,
         (CASE WHEN na < 136 OR na > 145 THEN 1 ELSE 0 END)
       + (CASE WHEN cl < 98 OR cl > 107 THEN 1 ELSE 0 END)
       + (CASE WHEN hco3 < 22 OR hco3 > 29 THEN 1 ELSE 0 END)
       + (CASE WHEN cr > 1.2 THEN 1 ELSE 0 END)
       + (CASE WHEN wbc < 4 OR wbc > 11 THEN 1 ELSE 0 END)
       + (CASE WHEN plt < 150 OR plt > 400 THEN 1 ELSE 0 END)
       + (CASE WHEN hb < 12 THEN 1 ELSE 0 END) AS n_abn
  FROM work_dlab.panel
  WHERE discharge_location <> 'HOSPICE'
    AND na IS NOT NULL AND cl IS NOT NULL AND hco3 IS NOT NULL
    AND cr IS NOT NULL AND wbc IS NOT NULL AND plt IS NOT NULL AND hb IS NOT NULL
) t
GROUP BY n_abn ORDER BY n_abn;
