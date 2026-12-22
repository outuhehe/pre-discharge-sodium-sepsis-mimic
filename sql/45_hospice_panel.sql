-- 45_hospice_panel.sql
-- Purpose: build the hospice-retained sensitivity panel and flow counts.
-- Primary t1_home excludes discharge_location = 'HOSPICE', which also removes
-- rows with NULL discharge_location. This panel keeps both HOSPICE and NULL
-- disposition rows, then reselects the first eligible hospitalisation per patient.
-- Output: out/hosp_pf.csv and out/hospice_flow_counts.csv.

DROP TABLE IF EXISTS work_dlab.hosp_pf;
CREATE TABLE work_dlab.hosp_pf AS
WITH elig AS (
    SELECT p.*,
           ROW_NUMBER() OVER (PARTITION BY p.subject_id
                              ORDER BY p.admittime, p.hadm_id) AS rn_subj
    FROM work_dlab.panel p
    WHERE p.sepsis3
      AND p.na IS NOT NULL
),
f AS (
    SELECT * FROM elig WHERE rn_subj = 1
),
ch AS (
    SELECT hadm_id, charlson_comorbidity_index
    FROM mimiciv_derived.charlson
),
vt AS (
    SELECT stay_id,
           bool_or(ventilation_status IN ('InvasiveVent','Tracheostomy')) AS vent_invasive,
           bool_or(ventilation_status = 'NonInvasiveVent') AS vent_noninvasive
    FROM mimiciv_derived.ventilation
    GROUP BY stay_id
),
rr AS (
    SELECT stay_id, bool_or(dialysis_active = 1) AS rrt_any
    FROM mimiciv_derived.rrt
    GROUP BY stay_id
)
SELECT f.hadm_id,
       f.subject_id,
       f.death30,
       CASE WHEN f.na < 136 THEN '<136'
            WHEN f.na < 138 THEN '136-137'
            WHEN f.na <= 141 THEN '138-141'
            WHEN f.na <= 145 THEN '142-145'
            ELSE '>145' END AS band,
       (f.discharge_location IN ('HOME','HOME HEALTH CARE')) AS is_home,
       f.discharge_location,
       (f.discharge_location = 'HOSPICE') AS hospice,
       (f.discharge_location IS NULL) AS dispo_missing,
       f.anchor_age,
       f.gender,
       f.sofa_max,
       f.los_hosp,
       f.los_icu,
       f.cr,
       f.hb,
       f.na,
       f.bun,
       ic.first_careunit,
       ch.charlson_comorbidity_index AS charlson,
       COALESCE(vt.vent_invasive, false) AS vent_invasive,
       COALESCE(vt.vent_noninvasive, false) AS vent_noninvasive,
       COALESCE(rr.rrt_any, false) AS rrt_any
FROM f
LEFT JOIN mimiciv_icu.icustays ic ON ic.stay_id = f.stay_id
LEFT JOIN ch ON ch.hadm_id = f.hadm_id
LEFT JOIN vt ON vt.stay_id = f.stay_id
LEFT JOIN rr ON rr.stay_id = f.stay_id;

CREATE INDEX ix_hosp_pf_hadm ON work_dlab.hosp_pf (hadm_id);
CREATE INDEX ix_hosp_pf_band ON work_dlab.hosp_pf (band);

-- Structural assertions for the frozen hospice-retained cohort.
SELECT count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject,
       sum(death30) AS d30,
       count(*) FILTER (WHERE hospice) AS n_hospice,
       count(*) FILTER (WHERE dispo_missing) AS n_dispo_missing,
       CASE WHEN count(*) = 18752
             AND sum(death30) = 1025
             AND count(*) = count(DISTINCT hadm_id)
             AND count(*) = count(DISTINCT subject_id)
             AND count(*) FILTER (WHERE hospice) = 250
             AND count(*) FILTER (WHERE dispo_missing) = 43
            THEN 'PASS' ELSE 'FAIL' END AS assert_hospice_panel
FROM work_dlab.hosp_pf;

SELECT CASE WHEN band = '138-141' THEN 'reference'
            WHEN band = '142-145' THEN 'exposed'
            ELSE 'other' END AS role,
       count(*) AS n,
       sum(death30) AS d30
FROM work_dlab.hosp_pf
WHERE cr IS NOT NULL AND hb IS NOT NULL
GROUP BY 1
ORDER BY 1;

SELECT 'complete_cases_all' AS panel,
       count(*) AS n_cc,
       sum(death30) AS d_cc
FROM work_dlab.hosp_pf
WHERE cr IS NOT NULL AND hb IS NOT NULL
UNION ALL
SELECT 'complete_cases_known_disposition' AS panel,
       count(*) AS n_cc,
       sum(death30) AS d_cc
FROM work_dlab.hosp_pf
WHERE cr IS NOT NULL AND hb IS NOT NULL
  AND discharge_location IS NOT NULL;

DROP TABLE IF EXISTS work_dlab.hosp_flow;
CREATE TABLE work_dlab.hosp_flow AS
SELECT 'sepsis3_admissions' AS step,
       count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject,
       sum(death30) AS d30
FROM work_dlab.panel
WHERE sepsis3
UNION ALL
SELECT 'excluded_hospice', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location = 'HOSPICE'
UNION ALL
SELECT 'excluded_missing_disposition', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel
WHERE sepsis3 AND discharge_location IS NULL
UNION ALL
SELECT 'retained_all_dispositions', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel
WHERE sepsis3
UNION ALL
SELECT 'retained_with_pre_discharge_sodium', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.panel
WHERE sepsis3 AND na IS NOT NULL
UNION ALL
SELECT 'first_admission_retained', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.hosp_pf
UNION ALL
SELECT 'complete_cases_retained', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.hosp_pf
WHERE cr IS NOT NULL AND hb IS NOT NULL
UNION ALL
SELECT 'complete_cases_known_disposition', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.hosp_pf
WHERE cr IS NOT NULL AND hb IS NOT NULL
  AND discharge_location IS NOT NULL;

COPY (SELECT hadm_id, subject_id, death30, band, is_home, discharge_location,
             hospice, dispo_missing, anchor_age, gender, sofa_max, los_hosp,
             los_icu, cr, hb, na, bun, first_careunit, charlson,
             vent_invasive, vent_noninvasive, rrt_any
      FROM work_dlab.hosp_pf
      ORDER BY hadm_id)
TO 'out/hosp_pf.csv' (FORMAT CSV, HEADER true);

COPY (SELECT step, n_hadm, n_subject, d30
      FROM work_dlab.hosp_flow)
TO 'out/hospice_flow_counts.csv' (FORMAT CSV, HEADER true);