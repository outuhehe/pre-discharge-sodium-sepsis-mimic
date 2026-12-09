-- dlab_06_normal.sql
-- Purpose: test the in-reference-range gradient hypothesis (sodium, bicarbonate) and the raw cells for the not-retested hypothesis
SET statement_timeout = '900s';

\echo '=== A) Sepsis survivors: discharge sodium within reference range (136-145) gradient ==='
SELECT CASE WHEN na IS NULL THEN 'missing'
            WHEN na < 136 THEN '0) <136'
            WHEN na <= 138 THEN '1) 136-138'
            WHEN na <= 141 THEN '2) 139-141'
            WHEN na <= 145 THEN '3) 142-145'
            ELSE '4) >145' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== B) Sepsis survivors: discharge bicarbonate within reference range (22-29) gradient ==='
SELECT CASE WHEN hco3 IS NULL THEN 'missing'
            WHEN hco3 < 22 THEN '0) <22'
            WHEN hco3 <= 24 THEN '1) 22-24'
            WHEN hco3 <= 26 THEN '2) 25-26'
            WHEN hco3 <= 29 THEN '3) 27-29'
            ELSE '4) >29' END AS band,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location <> 'HOSPICE'
GROUP BY 1 ORDER BY 1;

\echo '=== C) No creatinine retest in the 24 h before discharge vs retested (missing treated as exposed) ==='
SELECT CASE WHEN cr IS NULL THEN 'no discharge creatinine' ELSE 'measured' END AS grp,
       count(*) AS n, sum(death30) AS d30, ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.panel
WHERE discharge_location <> 'HOSPICE'
GROUP BY 1;
