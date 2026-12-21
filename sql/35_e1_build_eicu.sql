-- DATA PROVENANCE (added 2026-12-07; full statement in README.md)
--   Source: eICU-CRD v2.0. Pollard T, Johnson A, Raffa J, Celi LA, Badawi O,
--   Mark R. eICU Collaborative Research Database (version 2.0). PhysioNet, 2019.
--   DOI 10.13026/C2WM1R. Local load: 200,859 patients, 208 hospitals.
--   Sepsis is identified by ICD-9 codes only (038, 99591, 99592, 78552). The
--   diagnosis table in this extraction carries no ICD-10 column. The four codes
--   capture 10,148 of the 15,538 admissions whose diagnosis string named sepsis
--   (65.3%), so the cohort is a coded subset and the analysis is read as a check
--   on direction rather than as validation in an unselected population.-- ============================================================
-- e1_build_eicu.sql -- eICU-CRD cohort for the direction-consistency analysis
-- Role: consistent direction, not external validation
-- Differences from MIMIC (must be stated in the main text):
--   (1) sepsis identified from ICD-9 diagnosis codes, not the Sepsis-3 derived table
--   (2) exposure landmark is 24 h before ICU discharge, not 24 h before hospital discharge
--   (3) outcome is in-hospital death within 28 days after ICU discharge, not post-discharge death
-- Definitions: adults >=18; first ICU stay per patient; discharged alive from ICU; sodium 100-200
-- ============================================================

DROP SCHEMA IF EXISTS work_eicu_na CASCADE;
CREATE SCHEMA work_eicu_na;

-- ---------- 1 Base population: sepsis ICD-9 + adults + first ICU stay per patient ----------
CREATE TABLE work_eicu_na.base AS
WITH dx AS (
  SELECT DISTINCT patientunitstayid
  FROM eicu_crd.diagnosis
  WHERE regexp_matches(icd9code, '^(038|99591|99592|78552)')
),
p AS (
  SELECT patientunitstayid, uniquepid, patienthealthsystemstayid,
         gender, age, hospitaladmitoffset,
         unitdischargeoffset, hospitaldischargeoffset,
         unitdischargestatus, hospitaldischargestatus,
         hospitaldischargeoffset - unitdischargeoffset AS post_icu_min,
         CASE WHEN age ~ '^[0-9]+$' THEN age::int
              WHEN age LIKE '>%'  THEN 90 END AS age_n,
         ROW_NUMBER() OVER (PARTITION BY uniquepid
                            ORDER BY hospitaladmitoffset ASC NULLS LAST,
                                     unitvisitnumber ASC, patientunitstayid ASC) AS rn
  FROM eicu_crd.patient
)
SELECT p.patientunitstayid, p.uniquepid, p.patienthealthsystemstayid, p.gender,
       p.age_n, p.unitdischargeoffset, p.hospitaldischargeoffset, p.post_icu_min,
       p.unitdischargestatus, p.hospitaldischargestatus
FROM p JOIN dx USING (patientunitstayid)
WHERE p.rn = 1 AND p.age_n >= 18;

CREATE INDEX ix_base_patientunitstayid_1 ON work_eicu_na.base (patientunitstayid);
ANALYZE work_eicu_na.base;

-- ---------- 2 Exposure: last sodium within 24 h before ICU discharge ----------
CREATE TABLE work_eicu_na.na_last AS
SELECT b.patientunitstayid,
       (array_agg(l.labresult ORDER BY l.labresultoffset DESC, l.labid DESC))[1] AS na_last,
       max(l.labresultoffset) AS na_offset_min,
       b.unitdischargeoffset - max(l.labresultoffset) AS gap_min
FROM work_eicu_na.base b
JOIN eicu_crd.lab l ON l.patientunitstayid = b.patientunitstayid
WHERE l.labname = 'sodium'
  AND l.labresult IS NOT NULL
  AND l.labresult BETWEEN 100 AND 200
  AND l.labresultoffset <= b.unitdischargeoffset
  AND l.labresultoffset >= b.unitdischargeoffset - 1440
GROUP BY b.patientunitstayid, b.unitdischargeoffset;

CREATE INDEX ix_na_last_patientunitstayid_2 ON work_eicu_na.na_last (patientunitstayid);

-- ---------- 3 Cohort: ICU survivors + exposure + outcome ----------
CREATE TABLE work_eicu_na.cohort AS
SELECT b.*, s.na_last, s.gap_min,
       a.acutephysiologyscore AS apache_aps,
       round(b.unitdischargeoffset / 1440.0, 3) AS icu_los_d,
       CASE WHEN s.na_last < 136 THEN '<136'
            WHEN s.na_last <= 138 THEN '136-138'
            WHEN s.na_last <= 141 THEN '139-141'
            WHEN s.na_last <= 145 THEN '142-145'
            ELSE '>145' END AS band,
       CASE WHEN s.na_last <= 143 THEN '142-143' ELSE '144-145' END AS sub_band,
       CASE WHEN b.hospitaldischargestatus = 'Expired'
             AND b.post_icu_min >= 0
             AND b.post_icu_min <= 40320 THEN 1 ELSE 0 END AS death28
FROM work_eicu_na.base b
JOIN work_eicu_na.na_last s USING (patientunitstayid)
LEFT JOIN eicu_crd.apachepatientresult a
       ON a.patientunitstayid = b.patientunitstayid AND a.apacheversion = 'IV'
WHERE b.unitdischargestatus = 'Alive';

-- ---------- 4 Checks ----------

SELECT count(*) AS n, count(DISTINCT uniquepid) AS n_pat FROM work_eicu_na.base;

SELECT count(*) AS n FROM work_eicu_na.na_last;

SELECT count(*) AS n, sum(death28) AS events,
       round(100.0*sum(death28)/count(*), 2) AS pct
FROM work_eicu_na.cohort;

SELECT band, count(*) AS n, sum(death28) AS d,
       round(100.0*sum(death28)/count(*), 2) AS pct
FROM work_eicu_na.cohort GROUP BY band ORDER BY band;

SELECT count(*) FILTER (WHERE apache_aps IS NULL) AS aps_missing,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY icu_los_d)::numeric, 1) AS icu_los_med,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY gap_min)::numeric, 0)   AS gap_med_min,
       count(*) FILTER (WHERE post_icu_min > 40320) AS hosp_dc_after_28d,
       count(*) FILTER (WHERE post_icu_min = 0)     AS icu_dc_eq_hosp_dc
FROM work_eicu_na.cohort;

COPY (SELECT c.patientunitstayid, c.uniquepid, c.band, c.sub_band, c.na_last, c.death28, c.age_n, c.gender, c.apache_aps, c.icu_los_d, c.gap_min, c.post_icu_min, p.hospitalid FROM work_eicu_na.cohort c LEFT JOIN eicu_crd.patient p ON p.patientunitstayid = c.patientunitstayid ORDER BY c.patientunitstayid) TO 'out/e1_eicu_cohort.csv' (FORMAT CSV, HEADER true);
