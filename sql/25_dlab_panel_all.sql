-- DATA PROVENANCE (added 2026-12-07; full statement in README.md and 10_dlab_base.sql)
--   Source: MIMIC-IV v3.1, DOI 10.13026/kpb9-mt58; local load 94,458 ICU stays,
--   546,028 admissions, 364,627 patients, extracted 2026-08-16.
--   Derived concepts: mimic-code@303d26c623dcc9c49cc0f204468d4acc2f063797.-- dlab_15_panel_all.sql
-- Purpose: T-2 build the hadm-level analysis panel (22,197 admissions, including repeat admissions) for the cluster-robust SE sensitivity
-- Only difference from dlab_11: rn_subj = 1 is not applied
-- Assertions: rows = 22,197, events = 1,102, hadm unique, subject not unique (expected 18,467)

DROP TABLE IF EXISTS work_dlab.t1_pa;
CREATE TABLE work_dlab.t1_pa AS
-- charlson source: mimiciv_derived.charlson. Internally it maps both ICD-9-CM and ICD-10-CM
-- code sets onto one comorbidity list, so the 2015 coding switch does not create two rulers; but it is computed from all discharge diagnoses,
-- so diagnoses that arose during the stay are counted and the value partly reflects the hospital course, not the admission comorbidity burden.
-- Manuscript link: Methods (B-10, ICD-9/10 mapping) and Limitations (B-11, no POA flag).
WITH ch AS (
    SELECT hadm_id, charlson_comorbidity_index FROM mimiciv_derived.charlson
),
vt AS (
    SELECT stay_id,
           bool_or(ventilation_status IN ('InvasiveVent','Tracheostomy')) AS vent_invasive,
           bool_or(ventilation_status = 'NonInvasiveVent')                  AS vent_noninvasive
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
       f.band,
       f.is_home,
       f.discharge_location,
       p.anchor_age,
       p.gender,
       p.sofa_max,
       p.los_hosp,
       p.los_icu,
       p.cr,
       p.hb,
       p.na,
       ic.first_careunit,
       ch.charlson_comorbidity_index AS charlson,
       COALESCE(vt.vent_invasive, false)    AS vent_invasive,
       COALESCE(vt.vent_noninvasive, false) AS vent_noninvasive,
       COALESCE(rr.rrt_any, false)          AS rrt_any
FROM work_dlab.t1_home f
JOIN work_dlab.panel p            ON p.hadm_id  = f.hadm_id
LEFT JOIN mimiciv_icu.icustays ic ON ic.stay_id = p.stay_id
LEFT JOIN ch                      ON ch.hadm_id = f.hadm_id
LEFT JOIN vt                      ON vt.stay_id = p.stay_id
LEFT JOIN rr                      ON rr.stay_id = p.stay_id;

CREATE INDEX ix_t1pa_hadm ON work_dlab.t1_pa (hadm_id);
CREATE INDEX ix_t1pa_subj ON work_dlab.t1_pa (subject_id);

SELECT count(*) AS n_rows,
       count(DISTINCT hadm_id)    AS n_hadm,
       count(DISTINCT subject_id) AS n_subj,
       sum(death30) AS d30,
       CASE WHEN count(*) = 22197 AND sum(death30) = 1102
             AND count(*) = count(DISTINCT hadm_id)
             AND count(DISTINCT subject_id) = 18467
            THEN 'PASS' ELSE 'FAIL' END AS assert_all
FROM work_dlab.t1_pa;

SELECT k AS n_hadm_per_subject, count(*) AS n_subject
FROM (SELECT subject_id, count(*) AS k FROM work_dlab.t1_pa GROUP BY subject_id) t
GROUP BY k ORDER BY k;

COPY (SELECT hadm_id, subject_id, death30, band, is_home, discharge_location, anchor_age, gender, sofa_max, los_hosp, los_icu, cr, hb, na, first_careunit, charlson, vent_invasive, vent_noninvasive, rrt_any FROM work_dlab.t1_pa ORDER BY hadm_id) TO 'out/t1_pa.csv' (FORMAT CSV, HEADER true);
