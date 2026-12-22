-- 33_dlab_eicu_export.sql
-- Purpose: rebuild the only eICU export in this package (read by R scripts but written by no script).
-- This file connects to the eicu database only (127.0.0.1:5431/eicu). eICU and MIMIC are separate databases,
-- and \copy cannot cross databases, so this is kept apart from 32_dlab_aux_exports.sql (six mimic exports),
-- one file per database, so no script switches database in the middle.
-- Prerequisite: run from the project root.
--   psql -h 127.0.0.1 -p 5431 -U postgres -d eicu -f sql/33_dlab_eicu_export.sql
-- Discipline: no SELECT *, column names spelled out, order identical to the existing CSV header; ORDER BY primary key for reproducibility.
-- Created: 2026-12-07
--
-- Export list (one file)
--   out/e1_eicu_cohort.csv  7,619 rows x 13 cols
--     source work_eicu_na.cohort (17 cols) joined to eicu_crd.patient (hospitalid, on patientunitstayid)
--     patientunitstayid is unique in eicu_crd.patient, so the join does not inflate rows (measured 7,619 -> 7,619)

\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------------
-- out/e1_eicu_cohort.csv
-- Source table: work_eicu_na.cohort joined to eicu_crd.patient
-- Columns: patientunitstayid, uniquepid, band, sub_band, na_last, death28, age_n,
--        gender, apache_aps, icu_los_d, gap_min, post_icu_min, hospitalid
-- Rows: 7,619
-- Date: 2026-12-07
-- ---------------------------------------------------------------------------
\copy (SELECT c.patientunitstayid, c.uniquepid, c.band, c.sub_band, c.na_last, c.death28, c.age_n, c.gender, c.apache_aps, c.icu_los_d, c.gap_min, c.post_icu_min, p.hospitalid FROM work_eicu_na.cohort c LEFT JOIN eicu_crd.patient p ON p.patientunitstayid = c.patientunitstayid ORDER BY c.patientunitstayid) TO 'out/e1_eicu_cohort.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
