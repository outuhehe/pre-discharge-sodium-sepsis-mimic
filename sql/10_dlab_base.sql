-- ===========================================================================
-- DATA PROVENANCE (added 2026-12-07; see README.md, section "Data provenance")
--
-- Source data
--   MIMIC-IV v3.1. Johnson A, Bulgarelli L, Pollard T, Gow B, Moody B, Horng S,
--   Celi LA, Mark R. MIMIC-IV (version 3.1). PhysioNet, 2024.
--   DOI 10.13026/kpb9-mt58
--   Version fingerprint of the local load: 94,458 ICU stays, 546,028 hospital
--   admissions, 364,627 patients. Local extraction date 2026-08-16.
--
-- Derived concept tables
--   Built with mimic-code@303d26c623dcc9c49cc0f204468d4acc2f063797
--   (commit dated 2026-09-01). Each of the six tables used in this package was
--   checked against that commit by regenerating it and comparing row by row:
--     sepsis3           byte-identical, 41,295 rows, md5 076a5a31821e6804ce36c32d15a16ab0
--                       (this table defines the cohort, so identity was required)
--     vasoactive_agent  no differences, 839,543 rows
--     charlson          one row differs: hadm_id 22770469, age_score 1 vs 2, an
--                       age-band boundary case at anchor_age 60; that admission
--                       is not in the analytic cohort (0 of 18,467)
--     ventilation       the regenerated table holds 144,928 stays against
--                       144,812 locally; within the cohort the invasive and
--                       non-invasive flags differ for 72 of 20,599 stays (0.35%)
--     kdigo_stages      not regenerated in this audit; column signature (15
--                       columns, including aki_stage_crrt and aki_stage_smoothed)
--                       matches the standard concept
--     rrt               not regenerated in this audit; column signature (5
--                       columns, including dialysis_type) matches the standard
--                       concept
--   charlson and ventilation differ because the local copies came from an
--   earlier mimic-code commit: the two clones available here (8bcbd19 and
--   303d26c) return identical output for both tables, so the difference is a
--   commit effect rather than a local modification. Cross-version
--   reproducibility of the whole pipeline was not tested; the package targets
--   MIMIC-IV v3.1 and mimic-code@303d26c as described above.
-- ===========================================================================
-- 10_dlab_base.sql
-- Purpose: build the parent cohort of patients who survived to discharge after an ICU stay (hadm level) and backfill 30-day post-discharge all-cause death
-- Definitions: adults (anchor_age >= 18); first ICU stay per hadm; in-hospital deaths excluded; death 1-30 days after discharge counted as the event
-- Guardrails: no real calendar year is applied to intime; follow-up uses dod::date - dischtime::date; boolean aggregation via bool_or

SET statement_timeout = '1800s';
SET maintenance_work_mem = '1GB';

CREATE SCHEMA IF NOT EXISTS work_dlab;

DROP TABLE IF EXISTS work_dlab.base;
CREATE TABLE work_dlab.base AS
WITH first_icu AS (
    SELECT hadm_id, stay_id, intime, outtime, los,
           ROW_NUMBER() OVER (PARTITION BY hadm_id ORDER BY intime) AS rn
    FROM mimiciv_icu.icustays
),
sep AS (
    SELECT stay_id, bool_or(sepsis3) AS sepsis3, max(sofa_score) AS sofa_max
    FROM mimiciv_derived.sepsis3
    GROUP BY stay_id
),
aki AS (
    SELECT stay_id, max(aki_stage) AS aki_max, max(aki_stage_creat) AS aki_creat_max
    FROM mimiciv_derived.kdigo_stages
    GROUP BY stay_id
)
SELECT a.subject_id,
       a.hadm_id,
       f.stay_id,
       p.anchor_age,
       p.gender,
       a.admittime,
       a.dischtime,
       a.discharge_location,
       ROUND((EXTRACT(EPOCH FROM (a.dischtime - a.admittime)) / 86400.0)::numeric, 2) AS los_hosp,
       f.los AS los_icu,
       COALESCE(sep.sepsis3, false) AS sepsis3,
       sep.sofa_max,
       COALESCE(aki.aki_max, 0) AS aki_max,
       p.dod,
       CASE WHEN p.dod IS NOT NULL
             AND p.dod::date > a.dischtime::date
             AND p.dod::date <= a.dischtime::date + 30
            THEN 1 ELSE 0 END AS death30,
       CASE WHEN p.dod IS NOT NULL THEN (p.dod::date - a.dischtime::date) END AS days_to_death
FROM mimiciv_hosp.admissions a
JOIN mimiciv_hosp.patients p ON p.subject_id = a.subject_id
JOIN first_icu f ON f.hadm_id = a.hadm_id AND f.rn = 1
LEFT JOIN sep ON sep.stay_id = f.stay_id
LEFT JOIN aki ON aki.stay_id = f.stay_id
WHERE p.anchor_age >= 18
  AND a.hospital_expire_flag = 0
  AND a.deathtime IS NULL
  AND a.dischtime > a.admittime;

CREATE INDEX ix_dlab_base_hadm ON work_dlab.base (hadm_id);
CREATE INDEX ix_dlab_base_subj ON work_dlab.base (subject_id);

-- Hot laboratory slice. Stages 13, 20, 22, 27, 28, 36 and 61 all join
-- labevents on hadm_id with a small itemid list and a 24-hour window.
-- labevents has no hadm_id index, so each stage used to scan millions of lab
-- rows. Build the slice once here; the stages then probe a narrow indexed table.
DROP TABLE IF EXISTS work_dlab.lab_hot;
CREATE TABLE work_dlab.lab_hot AS
SELECT hadm_id, itemid, charttime, valuenum, value, valueuom, specimen_id
FROM mimiciv_hosp.labevents
WHERE itemid IN (50983, 50912, 51222, 51301, 51006);

CREATE INDEX ix_lab_hot_hadm_item_time
    ON work_dlab.lab_hot (hadm_id, itemid, charttime)
    INCLUDE (valuenum, specimen_id);

-- Covering partial index for the whole-database 50983 count in stage 36 and
-- the sodium-only scan in stage 28. It carries every column those two stages
-- read, so both can run index-only.
CREATE INDEX ix_lab_hot_na
    ON work_dlab.lab_hot (itemid)
    INCLUDE (hadm_id, charttime, valuenum, value, valueuom)
    WHERE itemid = 50983;

ANALYZE work_dlab.lab_hot;

\echo '=== 1) Parent cohort size ==='
SELECT count(*) AS n_hadm,
       count(DISTINCT subject_id) AS n_subject,
       sum(death30) AS death30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct_death30
FROM work_dlab.base;

\echo '=== 2) Stratified by population (sepsis3 x AKI) ==='
SELECT sepsis3,
       (aki_max >= 1) AS any_aki,
       count(*) AS n,
       sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct,
       ROUND(AVG(anchor_age)::numeric, 1) AS age_mean,
       ROUND(AVG(los_hosp)::numeric, 1) AS los_hosp_mean
FROM work_dlab.base
GROUP BY 1, 2
ORDER BY 1, 2;

\echo '=== 3) Discharge disposition distribution (top 12) ==='
SELECT discharge_location, count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.base
GROUP BY 1
ORDER BY n DESC
LIMIT 12;

\echo '=== 4) Sepsis without AKI subgroup (for a no-AKI-is-not-no-risk question) ==='
SELECT count(*) AS n, sum(death30) AS d30,
       ROUND(100.0 * sum(death30) / count(*), 2) AS pct
FROM work_dlab.base
WHERE sepsis3 AND aki_max = 0;
