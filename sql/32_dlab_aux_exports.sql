-- 32_dlab_aux_exports.sql
-- Purpose: rebuild the six auxiliary CSVs in this package that R scripts read but no script wrote (mimic database part).
--       This file connects to the mimic database only (127.0.0.1:5431/mimic); the eICU export is in dlab_22b.
-- Prerequisite: run from the project root so the relative out/ path in \copy lands in the right place.
--   psql -h 127.0.0.1 -p 5431 -U postgres -d mimic -f sql/32_dlab_aux_exports.sql
-- Discipline: no SELECT *, column names spelled out, order identical to the existing CSV header; ORDER BY primary key for reproducibility.
-- Created: 2026-12-07
--
-- Export list (six files)
--   out/t1_readm.csv         18,467 rows x  8 cols  source work_dlab.t1_readm
--   out/na_hosp.csv          18,467 rows x 15 cols  source work_dlab.na_hosp
--   out/t1_pf_v3.csv         18,467 rows x 22 cols  source work_dlab.t1_pf_v3 (22 of 26 cols)
--   out/t1_pa_full.csv       29,837 rows x 12 cols  source work_dlab.panel (sepsis3 and not HOSPICE)
--   out/e1_anchor_group.csv 364,627 rows x  2 cols  source mimiciv_hosp.patients
--   out/r44_hadm_year.csv   546,028 rows x  2 cols  source mimiciv_hosp.admissions joined to patients
--
-- Note: all six files were previously produced by manual \copy; the audit found readers but no writers.
--       This script rebuilds same-name same-column files only; it adds no definitions and changes no values.

\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------------
-- 1) out/t1_readm.csv
-- Source table: work_dlab.t1_readm (built by sql/29_dlab_readm.sql)
-- Columns: hadm_id, subject_id, dischtime, death30, readm_time, readm30, readm_days, comp30
-- Rows: 18,467
-- Date: 2026-12-07
-- ---------------------------------------------------------------------------
\copy (SELECT hadm_id, subject_id, dischtime, death30, readm_time, readm30, readm_days, comp30 FROM work_dlab.t1_readm ORDER BY hadm_id) TO 'out/t1_readm.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 2) out/na_hosp.csv
-- Source table: work_dlab.na_hosp (built by sql/28_dlab_methods.sql)
-- Columns: hadm_id, subject_id, na_dc, band, death30, nadir_na, peak_na, n_na,
--        pre_nadir, pre_peak, pre_n, dod, death90, death365, days_to_death
-- Rows: 18,467
-- Date: 2026-12-07
-- ---------------------------------------------------------------------------
\copy (SELECT hadm_id, subject_id, na_dc, band, death30, nadir_na, peak_na, n_na, pre_nadir, pre_peak, pre_n, dod, death90, death365, days_to_death FROM work_dlab.na_hosp ORDER BY hadm_id) TO 'out/na_hosp.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 3) out/t1_pf_v3.csv
-- Source table: work_dlab.t1_pf_v3 (built by sql/23_dlab_export.sql, 26 columns in total)
-- Columns: 22 selected, excluding discharge_location, admittime, dischtime, na_adm_time
--        hadm_id, subject_id, death30, band, is_home, anchor_age, gender, sofa_max,
--        los_hosp, los_icu, cr, hb, na, na_adm, na_adm_hrs, first_careunit,
--        charlson, vent_invasive, vent_noninvasive, rrt_any, aki_max, vaso_any
-- Rows: 18,467
-- Date: 2026-12-07
-- Note: this file is not a superset of t1_pf (it has na_adm/aki_max/vaso_any and lacks discharge_location/bun),
--       and 15 scripts including R/12, 13, 14, 14b and 22 read it, so it cannot be marked as a legacy copy.
-- ---------------------------------------------------------------------------
\copy (SELECT hadm_id, subject_id, death30, band, is_home, anchor_age, gender, sofa_max, los_hosp, los_icu, cr, hb, na, na_adm, na_adm_hrs, first_careunit, charlson, vent_invasive, vent_noninvasive, rrt_any, aki_max, vaso_any FROM work_dlab.t1_pf_v3 ORDER BY hadm_id) TO 'out/t1_pf_v3.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 4) out/t1_pa_full.csv
-- Source table: work_dlab.panel (rebuilt by sql/25_dlab_panel_all.sql)
-- Filter: sepsis3 = true AND discharge_location <> 'HOSPICE' -> flow step 3, 29,837 rows
-- Columns: hadm_id, subject_id, death30, na, anchor_age, gender, sofa_max, los_hosp,
--        discharge_location, cr, hb, aki_max
-- Rows: 29,837
-- Date: 2026-12-07
-- Guard: cr guard 0 < cr < 50, zeros set to missing (this table is the post-guard version; before the rebuild four rows had cr=0, now NULL)
-- ---------------------------------------------------------------------------
\copy (SELECT hadm_id, subject_id, death30, na, anchor_age, gender, sofa_max, los_hosp, discharge_location, cr, hb, aki_max FROM work_dlab.panel WHERE sepsis3 AND discharge_location <> 'HOSPICE' ORDER BY hadm_id) TO 'out/t1_pa_full.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 5) out/e1_anchor_group.csv
-- Source table: mimiciv_hosp.patients
-- Columns: subject_id, anchor_year_group
-- Rows: 364,627
-- Date: 2026-12-07
-- ---------------------------------------------------------------------------
\copy (SELECT subject_id, anchor_year_group FROM mimiciv_hosp.patients ORDER BY subject_id) TO 'out/e1_anchor_group.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 6) out/r44_hadm_year.csv
-- Source table: mimiciv_hosp.admissions joined to mimiciv_hosp.patients (on subject_id)
-- Columns: hadm_id, anchor_year_group
-- Rows: 546,028
-- Date: 2026-12-07
-- ---------------------------------------------------------------------------
\copy (SELECT a.hadm_id, p.anchor_year_group FROM mimiciv_hosp.admissions a JOIN mimiciv_hosp.patients p ON p.subject_id = a.subject_id ORDER BY a.hadm_id) TO 'out/r44_hadm_year.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ---------------------------------------------------------------------------
-- 7) out/base_aki.csv
-- Source table: work_dlab.panel (all admissions, AKI stage kept)
-- Columns: hadm_id, aki_max
-- Rows: 75,766
-- Date: 2026-12-08
-- Read by R/x2_na_traj_sens.R (AKI x discharge band interaction). No script wrote
-- this file before B69, so the sensitivity could not run from a clean checkout.
-- ---------------------------------------------------------------------------
\copy (SELECT hadm_id, aki_max FROM work_dlab.panel ORDER BY hadm_id) TO 'out/base_aki.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
