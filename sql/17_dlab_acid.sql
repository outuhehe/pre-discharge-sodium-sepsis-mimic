-- dlab_07_acid.sql
-- Purpose: cells for uncorrected hyperchloremic (normal-AG) metabolic acidosis at discharge and for discharge total calcium
SET statement_timeout = '900s';

\echo '=== A) Sepsis survivors: discharge chloride bands ==='
SELECT CASE WHEN cl IS NULL THEN 'missing'
            WHEN cl <= 100 THEN '1) <=100'
            WHEN cl <= 107 THEN '2) 101-107'
            WHEN cl <= 112 THEN '3) 108-112'
            ELSE '4) >112' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== B) Sepsis survivors: hyperchloremic acidosis 2x2 (Cl>107 and HCO3<22 and AG<=12) ==='
SELECT CASE WHEN cl IS NULL OR hco3 IS NULL OR ag IS NULL THEN 'missing'
            WHEN cl > 107 AND hco3 < 22 AND ag <= 12 THEN '1) hyperchloremic acidosis'
            WHEN ag > 12 AND hco3 < 22 THEN '2) high-AG acidosis'
            WHEN hco3 < 22 THEN '3) other low HCO3'
            ELSE '4) no acidosis' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== C) All ICU survivors: discharge total calcium bands (coverage 55.6%) ==='
SELECT CASE WHEN ca IS NULL THEN 'missing'
            WHEN ca < 7.5 THEN '1) <7.5'
            WHEN ca < 8.2 THEN '2) 7.5-8.1'
            WHEN ca <= 10.2 THEN '3) 8.2-10.2'
            ELSE '4) >10.2' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel WHERE discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== D) Same population: hyperchloremic acidosis among non-sepsis patients (extrapolation check) ==='
SELECT CASE WHEN cl IS NULL OR hco3 IS NULL OR ag IS NULL THEN 'missing'
            WHEN cl > 107 AND hco3 < 22 AND ag <= 12 THEN '1) hyperchloremic acidosis'
            ELSE '2) others' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel WHERE NOT sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;
