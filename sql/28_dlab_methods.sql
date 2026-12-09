-- dlab_18_methods.sql
-- Purpose: add three field groups to the T1 panel for methodological comparison with the literature
--   1) in-hospital peak, nadir and number of sodium measurements (information bias and overall state)
--   2) peak/nadir/count outside the last 24 h before discharge (separate a late rise from a persistently high value)
--   3) death at 90 and 365 days after discharge (multiple follow-up windows)
-- Definitions: follow-up as in 10_dlab_base, dod::date > dischtime::date and <= dischtime::date + N
-- Guardrail check: no real year on intime; itemid verified against d_labitems; cast to ::numeric before round

\echo '=== 0. itemid check ==='
SELECT itemid, label, fluid, category, COUNT(*) AS n_rows
FROM mimiciv_hosp.d_labitems
WHERE label ILIKE '%sodium%' AND fluid = 'Blood'
GROUP BY itemid, label, fluid, category
ORDER BY itemid;

\echo '=== 1. Build na_hosp ==='
DROP TABLE IF EXISTS work_dlab.na_hosp;
CREATE TABLE work_dlab.na_hosp AS
WITH na_item AS (
    SELECT itemid
    FROM mimiciv_hosp.d_labitems
    WHERE itemid = 50983
      AND label = 'Sodium' AND fluid = 'Blood' AND category = 'Chemistry'
),
na AS (
    SELECT le.hadm_id, le.valuenum, le.charttime
    FROM mimiciv_hosp.labevents le
    JOIN na_item i ON i.itemid = le.itemid
    WHERE le.valuenum BETWEEN 90 AND 190
      AND lower(le.valueuom) IN ('meq/l', 'mmol/l')
),
agg AS (
    SELECT a.hadm_id,
           MIN(n.valuenum) AS nadir_na,
           MAX(n.valuenum) AS peak_na,
           COUNT(*)        AS n_na,
           MIN(CASE WHEN n.charttime < h.dischtime - INTERVAL '24 hours'
                    THEN n.valuenum END) AS pre_nadir,
           MAX(CASE WHEN n.charttime < h.dischtime - INTERVAL '24 hours'
                    THEN n.valuenum END) AS pre_peak,
           COUNT(CASE WHEN n.charttime < h.dischtime - INTERVAL '24 hours'
                      THEN 1 END) AS pre_n
    FROM work_dlab.t1_pf_v3 a
    JOIN mimiciv_hosp.admissions h ON h.hadm_id = a.hadm_id
    JOIN na n ON n.hadm_id = a.hadm_id
             AND n.charttime >= h.admittime
             AND n.charttime <= h.dischtime
    GROUP BY a.hadm_id
)
SELECT a.hadm_id,
       a.subject_id,
       a.na            AS na_dc,
       a.band,
       a.death30,
       g.nadir_na,
       g.peak_na,
       g.n_na,
       g.pre_nadir,
       g.pre_peak,
       g.pre_n,
       p.dod,
       CASE WHEN p.dod IS NOT NULL
             AND p.dod::date > h.dischtime::date
             AND p.dod::date <= h.dischtime::date + 90
            THEN 1 ELSE 0 END AS death90,
       CASE WHEN p.dod IS NOT NULL
             AND p.dod::date > h.dischtime::date
             AND p.dod::date <= h.dischtime::date + 365
            THEN 1 ELSE 0 END AS death365,
       CASE WHEN p.dod IS NOT NULL
            THEN (p.dod::date - h.dischtime::date) END AS days_to_death
FROM work_dlab.t1_pf_v3 a
JOIN mimiciv_hosp.admissions h ON h.hadm_id = a.hadm_id
JOIN mimiciv_hosp.patients p ON p.subject_id = a.subject_id
LEFT JOIN agg g ON g.hadm_id = a.hadm_id;

\echo '=== 2. Row and event count check (must be 18,467 / 847) ==='
SELECT COUNT(*) AS n,
       COUNT(DISTINCT hadm_id) AS n_hadm,
       SUM(death30) AS d30,
       SUM(death90) AS d90,
       SUM(death365) AS d365,
       COUNT(*) FILTER (WHERE n_na IS NULL) AS n_no_hosp_na,
       COUNT(*) FILTER (WHERE pre_n = 0) AS n_no_pre_na
FROM work_dlab.na_hosp;

\echo '=== 3. Measurement counts and peak/nadir distribution ==='
SELECT ROUND(AVG(n_na)::numeric, 1) AS mean_n_na,
       MIN(n_na) AS min_n_na,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY n_na) AS med_n_na,
       MAX(n_na) AS max_n_na,
       ROUND(AVG(peak_na)::numeric, 1) AS mean_peak,
       ROUND(AVG(nadir_na)::numeric, 1) AS mean_nadir,
       ROUND(AVG(peak_na - nadir_na)::numeric, 1) AS mean_range
FROM work_dlab.na_hosp;

\echo '=== 4. In-hospital peak by band (persistently high vs rising only before discharge) ==='
SELECT band,
       COUNT(*) AS n,
       SUM(death30) AS d30,
       ROUND(AVG(na_dc)::numeric, 1) AS mean_dc,
       ROUND(AVG(pre_peak)::numeric, 1) AS mean_pre_peak,
       ROUND(AVG(peak_na)::numeric, 1) AS mean_peak,
       COUNT(*) FILTER (WHERE pre_peak > 145) AS n_pre_peak_gt145,
       COUNT(*) FILTER (WHERE pre_peak <= 145 AND na_dc > 145) AS n_new_gt145
FROM work_dlab.na_hosp
GROUP BY band
ORDER BY band;

\echo '=== 5. Event rates in the multiple follow-up windows ==='
SELECT band,
       COUNT(*) AS n,
       ROUND(100.0 * SUM(death30) / COUNT(*), 1) AS pct30,
       ROUND(100.0 * SUM(death90) / COUNT(*), 1) AS pct90,
       ROUND(100.0 * SUM(death365) / COUNT(*), 1) AS pct365
FROM work_dlab.na_hosp
GROUP BY band
ORDER BY band;
