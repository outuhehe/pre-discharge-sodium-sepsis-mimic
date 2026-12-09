-- dlab_01_dis_lab.sql
-- Purpose: take the last lab value within 24 h before discharge per case (unique hadm x itemid) and assess availability
-- Discipline: no correlated subquery scanning labevents row by row; single hash join + DISTINCT ON; tie-break on specimen_id so the pick is not arbitrary

SET statement_timeout = '900s';

DROP TABLE IF EXISTS work_dlab.dis_lab;
CREATE TABLE work_dlab.dis_lab AS
SELECT DISTINCT ON (b.hadm_id, l.itemid)
       b.hadm_id,
       l.itemid,
       l.valuenum,
       l.valueuom,
       l.charttime
FROM work_dlab.base b
JOIN mimiciv_hosp.labevents l ON l.hadm_id = b.hadm_id
WHERE l.valuenum IS NOT NULL
  AND l.itemid IN (50983, 50902, 50882, 50868, 50862, 50912, 51244, 51245,
                   51222, 50863, 50927, 50861, 50885, 51301, 51265, 51256,
                   50813, 50893, 51006)
  -- A-01 physiologic guard (added 2026-12-07): out-of-range values are treated as entry errors and set to missing; patients are never dropped.
  --   Creatinine 50912: 0 < v < 50 mg/dL. Observed range 0-19.3; two zero values were caught.
  --   Sodium 50983: 90-190 mmol/L. Observed 117-170; nothing caught, guard only.
  --   Hemoglobin 51222: 2-25 g/dL. Observed 4.7-18.7; nothing caught, guard only.
  -- Note: only values are filtered here, no patient-level exclusion; patients and sodium values are retained, MI cohort row count unchanged.
  AND (l.itemid <> 50912 OR (l.valuenum > 0   AND l.valuenum < 50))
  AND (l.itemid <> 50983 OR (l.valuenum >= 90 AND l.valuenum <= 190))
  AND (l.itemid <> 51222 OR (l.valuenum >= 2  AND l.valuenum <= 25))
  -- C-08 window convention: the discharge window is closed at both ends [dischtime-24h, dischtime] because exposure is defined at the moment of discharge;
  --   the peak window is [admittime, dischtime-24h), left-closed right-open, so the two windows are complementary and a boundary record is counted once.
  AND l.charttime >= b.dischtime - interval '24 hour'
  AND l.charttime <= b.dischtime
ORDER BY b.hadm_id, l.itemid, l.charttime DESC, l.specimen_id DESC;

CREATE INDEX ix_dlab_dis_hadm ON work_dlab.dis_lab (hadm_id);

\echo '=== 1) Availability of each discharge lab (denominator 75,766) ==='
SELECT itemid,
       max(valueuom) AS uom,
       count(*) AS n_hadm,
       ROUND(100.0 * count(*) / 75766, 1) AS pct_cover,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY valuenum)::numeric, 2) AS p50,
       ROUND(percentile_cont(0.25) WITHIN GROUP (ORDER BY valuenum)::numeric, 2) AS p25,
       ROUND(percentile_cont(0.75) WITHIN GROUP (ORDER BY valuenum)::numeric, 2) AS p75
FROM work_dlab.dis_lab
GROUP BY itemid
ORDER BY pct_cover DESC;

\echo '=== 2) Availability within the sepsis survivor subgroup (n=31,116) ==='
SELECT d.itemid, count(*) AS n_hadm,
       ROUND(100.0 * count(*) / 31116, 1) AS pct_cover,
       ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY d.valuenum)::numeric, 2) AS p50
FROM work_dlab.dis_lab d
JOIN work_dlab.base b ON b.hadm_id = d.hadm_id
WHERE b.sepsis3
GROUP BY d.itemid
ORDER BY pct_cover DESC;

\echo '=== 3) Can AG be computed when Na+Cl+HCO3 are all present ==='
SELECT count(*) AS n_triple
FROM (
  SELECT hadm_id
  FROM work_dlab.dis_lab
  WHERE itemid IN (50983, 50902, 50882)
  GROUP BY hadm_id
  HAVING count(DISTINCT itemid) = 3
) t;
