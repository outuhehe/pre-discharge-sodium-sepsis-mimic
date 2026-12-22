-- DATA PROVENANCE (added 2026-12-07; full statement in README.md and 10_dlab_base.sql)
--   Source: MIMIC-IV v3.1, DOI 10.13026/kpb9-mt58; local load 94,458 ICU stays,
--   546,028 admissions, 364,627 patients, extracted 2026-08-16.
--   Derived concepts: mimic-code@303d26c623dcc9c49cc0f204468d4acc2f063797.-- 21_dlab_panel_first.sql
-- Purpose: build the analysis panel under the first sepsis admission per patient definition, with uniqueness checks and structural assertions
-- Discipline: uniqueness of the B5 derived tables already verified (charlson unique per hadm; ventilation/rrt multiple rows per stay, aggregate first)
--       For multiple admissions, ROW_NUMBER already picks the first; post-join row count must equal rn_subj=1 rows in t1_home
-- Guardrail check: no real calendar year applied to intime; no correlated subquery scanning labevents row by row
SET statement_timeout = '1800s';

\echo '=== 0) Upstream row counts (alignment anchors) ==='
SELECT 't1_home' AS t, count(*) AS rows, count(DISTINCT subject_id) AS subj, sum(death30) AS d30
FROM work_dlab.t1_home
UNION ALL
SELECT 't1_home_first', count(*), count(DISTINCT subject_id), sum(death30)
FROM work_dlab.t1_home WHERE rn_subj = 1;

DROP TABLE IF EXISTS work_dlab.t1_pf;
CREATE TABLE work_dlab.t1_pf AS
-- charlson source: mimiciv_derived.charlson. Internally it maps both ICD-9-CM and ICD-10-CM
-- code sets onto one comorbidity list, so the 2015 coding switch does not create two rulers; but it is computed from all discharge diagnoses,
-- so diagnoses that arose during the stay are counted and the value partly reflects the hospital course, not the admission comorbidity burden.
-- Manuscript link: Methods (B-10, ICD-9/10 mapping) and Limitations (B-11, no POA flag).
WITH f AS (
    SELECT hadm_id, subject_id, death30, band, is_home, discharge_location, admittime
    FROM work_dlab.t1_home
    WHERE rn_subj = 1
),
ch AS (
    SELECT hadm_id, charlson_comorbidity_index FROM mimiciv_derived.charlson
),
vt AS (
    -- ventilation includes non-ventilatory states such as SupplementalOxygen, so a plain bool_or would label 87% of patients as ventilated
    -- must split: invasive (InvasiveVent + Tracheostomy) and non-invasive (NonInvasiveVent) separately
    SELECT stay_id,
           bool_or(ventilation_status IN ('InvasiveVent','Tracheostomy')) AS vent_invasive,
           bool_or(ventilation_status = 'NonInvasiveVent')                  AS vent_noninvasive
    FROM mimiciv_derived.ventilation
    GROUP BY stay_id
),
rr AS (
    -- dialysis_active is integer(0/1), not boolean, so it must be compared explicitly before aggregation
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
       p.bun,
       ic.first_careunit,
       ch.charlson_comorbidity_index AS charlson,
       COALESCE(vt.vent_invasive, false)    AS vent_invasive,
       COALESCE(vt.vent_noninvasive, false) AS vent_noninvasive,
       COALESCE(rr.rrt_any, false)     AS rrt_any
FROM f
JOIN work_dlab.panel p          ON p.hadm_id  = f.hadm_id
LEFT JOIN mimiciv_icu.icustays ic ON ic.stay_id = p.stay_id
LEFT JOIN ch                    ON ch.hadm_id  = f.hadm_id
LEFT JOIN vt                    ON vt.stay_id  = p.stay_id
LEFT JOIN rr                    ON rr.stay_id  = p.stay_id;

CREATE INDEX ix_t1pf_hadm ON work_dlab.t1_pf (hadm_id);
CREATE INDEX ix_t1pf_band ON work_dlab.t1_pf (band);

\echo '=== A1) Assertion: panel rows = first-admission cases (must be equal) ==='
SELECT (SELECT count(*) FROM work_dlab.t1_pf)                         AS n_panel,
       (SELECT count(*) FROM work_dlab.t1_home WHERE rn_subj = 1)     AS n_first,
       CASE WHEN (SELECT count(*) FROM work_dlab.t1_pf)
               = (SELECT count(*) FROM work_dlab.t1_home WHERE rn_subj = 1)
            THEN 'PASS' ELSE 'FAIL: fan-out or missing join' END AS assert_rows;

\echo '=== A2) Assertion: hadm_id and subject_id both unique ==='
SELECT count(*) AS n,
       count(DISTINCT hadm_id)    AS n_hadm,
       count(DISTINCT subject_id) AS n_subj,
       CASE WHEN count(*) = count(DISTINCT hadm_id)
             AND count(*) = count(DISTINCT subject_id)
            THEN 'PASS' ELSE 'FAIL' END AS assert_unique
FROM work_dlab.t1_pf;

\echo '=== A3) Covariate missingness profile (rates >10% must be reported in the main text) ==='
SELECT count(*) AS n,
       ROUND(100.0*sum(CASE WHEN charlson   IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_charlson,
       ROUND(100.0*sum(CASE WHEN sofa_max   IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_sofa,
       ROUND(100.0*sum(CASE WHEN cr         IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_cr,
       ROUND(100.0*sum(CASE WHEN hb         IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_hb,
       ROUND(100.0*sum(CASE WHEN los_hosp   IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_los,
       ROUND(100.0*sum(CASE WHEN first_careunit IS NULL THEN 1 ELSE 0 END)/count(*),2) AS pct_miss_careunit
FROM work_dlab.t1_pf;

\echo '=== B1) Five bands: first-admission n / events / crude OR (reference 139-141) ==='
WITH s AS (
    SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
    FROM work_dlab.t1_pf GROUP BY band
), ref AS (
    SELECT n AS n0, d AS d0 FROM s WHERE band = '139-141'
)
SELECT s.band, s.n::int AS n, s.d::int AS d30,
       ROUND(100.0*s.d/s.n, 2) AS pct,
       ROUND(((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             - 1.96*sqrt(1/s.d+1/(s.n-s.d)+1/ref.d0+1/(ref.n0-ref.d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((s.d/(s.n-s.d))/(ref.d0/(ref.n0-ref.d0)))
             + 1.96*sqrt(1/s.d+1/(s.n-s.d)+1/ref.d0+1/(ref.n0-ref.d0)))::numeric, 3) AS OR_hi
FROM s CROSS JOIN ref
ORDER BY CASE s.band WHEN '<136' THEN 1 WHEN '136-138' THEN 2 WHEN '139-141' THEN 3
                     WHEN '142-145' THEN 4 ELSE 5 END;

\echo '=== B2) Event-count gate (threshold 40) ==='
SELECT band, sum(death30)::int AS events,
       CASE WHEN sum(death30) >= 40 THEN 'PASS (>=40)'
            ELSE 'FAIL (<40) report point estimate only' END AS gate40
FROM work_dlab.t1_pf
GROUP BY band
ORDER BY CASE band WHEN '<136' THEN 1 WHEN '136-138' THEN 2 WHEN '139-141' THEN 3
                   WHEN '142-145' THEN 4 ELSE 5 END;

\echo '=== B3) Anchor reproduction: home subgroup, first admission, 142-145 should equal 1,309 / 21 ==='
SELECT band, count(*) AS n, sum(death30) AS d30
FROM work_dlab.t1_pf WHERE is_home AND band IN ('142-145','139-141')
GROUP BY band ORDER BY band;

\echo '=== B4) True event count for >145 (sample-size premise of the positive control) ==='
SELECT band, count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct,
       CASE WHEN sum(death30) >= 40 THEN 'PASS (>=40): adjusted OR reportable'
            ELSE 'FAIL (<40): directional positive control only' END AS gate40
FROM work_dlab.t1_pf WHERE band = '>145' GROUP BY band;

\echo '=== C1) Covariate distribution (continuous: mean; categorical: percentage) ==='
SELECT ROUND(AVG(anchor_age)::numeric,1) AS age,
       ROUND(100.0*AVG(CASE WHEN gender='M' THEN 1 ELSE 0 END),1) AS pct_male,
       ROUND(AVG(charlson)::numeric,2) AS charlson,
       ROUND(AVG(sofa_max)::numeric,2) AS sofa,
       ROUND(100.0*AVG(CASE WHEN vent_invasive THEN 1 ELSE 0 END),1) AS pct_vent_inv,
       ROUND(100.0*AVG(CASE WHEN vent_noninvasive THEN 1 ELSE 0 END),1) AS pct_vent_niv,
       ROUND(100.0*AVG(CASE WHEN rrt_any  THEN 1 ELSE 0 END),1) AS pct_rrt,
       ROUND(AVG(los_hosp)::numeric,2) AS los_hosp,
       ROUND(100.0*AVG(CASE WHEN is_home THEN 1 ELSE 0 END),1) AS pct_home,
       ROUND(AVG(cr)::numeric,2) AS cr, ROUND(AVG(hb)::numeric,2) AS hb
FROM work_dlab.t1_pf;

\echo '=== C2) ICU type distribution (first_careunit) ==='
SELECT first_careunit, count(*) AS n, sum(death30) AS d30,
       ROUND(100.0*sum(death30)/count(*),2) AS pct
FROM work_dlab.t1_pf GROUP BY 1 ORDER BY n DESC;
