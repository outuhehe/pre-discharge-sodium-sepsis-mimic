-- DATA PROVENANCE (added 2026-12-07; full statement in README.md and 10_dlab_base.sql)
--   Source: MIMIC-IV v3.1, DOI 10.13026/kpb9-mt58; local load 94,458 ICU stays,
--   546,028 admissions, 364,627 patients, extracted 2026-08-16.
--   Derived concepts: mimic-code@303d26c623dcc9c49cc0f204468d4acc2f063797.-- dlab_17_adm_na.sql
-- Purpose: add admission sodium (same definitions as adm_hb/adm_cr/adm_wbc), AKI stage, and a vasopressor flag to the T1 panel
-- Definitions locked in:
--   na_adm = first serum sodium in the admission window (admittime .. admittime+24h), itemid 50983 (Chemistry)
--   Same itemid as discharge sodium, so the two are directly comparable
-- Checklist: B3 exposure reproducible, B5 uniqueness verified, C1 no real year on intime, C5 itemid verified
SET statement_timeout = '1800s';

\echo '=== 0) Same-source check: discharge and admission sodium share an itemid ==='
SELECT itemid, label, fluid, category
FROM mimiciv_hosp.d_labitems
WHERE itemid = 50983;

DROP TABLE IF EXISTS work_dlab.adm_na;
CREATE TABLE work_dlab.adm_na AS
SELECT t.hadm_id,
       x.valuenum  AS na_adm,
       x.charttime AS na_adm_time
FROM work_dlab.t1_pf t
JOIN work_dlab.panel p ON p.hadm_id = t.hadm_id
CROSS JOIN LATERAL (
    SELECT l.valuenum, l.charttime, l.specimen_id
    FROM work_dlab.lab_hot l
    WHERE l.hadm_id = t.hadm_id
      AND l.itemid = 50983
      AND l.valuenum IS NOT NULL
      AND l.charttime >= p.admittime
      AND l.charttime <= p.admittime + interval '24 hour'
    ORDER BY l.charttime, l.specimen_id
    LIMIT 1
) x;

CREATE INDEX ix_admna_hadm ON work_dlab.adm_na (hadm_id);

\echo '=== 1) Vasopressor flag (any NE/Epi/Dopamine > 0 during the ICU stay) ==='
DROP TABLE IF EXISTS work_dlab.vaso;
CREATE TABLE work_dlab.vaso AS
SELECT stay_id,
       bool_or(COALESCE(norepinephrine,0) > 0
            OR COALESCE(epinephrine,0)   > 0
            OR COALESCE(dopamine,0)      > 0) AS vaso_any
FROM mimiciv_derived.vasoactive_agent
GROUP BY stay_id;

\echo '=== 2) Panel v3 ==='
DROP TABLE IF EXISTS work_dlab.t1_pf_v3;
CREATE TABLE work_dlab.t1_pf_v3 AS
SELECT t.*,
       p.admittime,
       p.dischtime,
       p.aki_max,
       a.na_adm,
       a.na_adm_time,
       ROUND((EXTRACT(EPOCH FROM (a.na_adm_time - p.admittime)) / 3600.0)::numeric, 2) AS na_adm_hrs,
       COALESCE(v.vaso_any, false) AS vaso_any
FROM work_dlab.t1_pf t
JOIN work_dlab.panel p     ON p.hadm_id = t.hadm_id
LEFT JOIN work_dlab.adm_na a ON a.hadm_id = t.hadm_id
LEFT JOIN work_dlab.vaso   v ON v.stay_id = p.stay_id;

CREATE INDEX ix_t1pfv3_hadm ON work_dlab.t1_pf_v3 (hadm_id);

\echo '=== A1) Assertion: 18,467 rows, hadm unique, 847 events ==='
SELECT count(*) AS n, count(DISTINCT hadm_id) AS n_hadm, sum(death30) AS d30,
       CASE WHEN count(*) = 18467 AND count(DISTINCT hadm_id) = 18467 AND sum(death30) = 847
            THEN 'PASS' ELSE 'FAIL' END AS assert_v3
FROM work_dlab.t1_pf_v3;

\echo '=== A2) Coverage: missing admission sodium, missing discharge sodium ==='
SELECT count(*) AS n,
       count(na_adm) AS n_na_adm,
       count(*) - count(na_adm) AS miss_na_adm,
       round(100.0*(count(*)-count(na_adm))/count(*), 2) AS pct_miss_na_adm,
       count(na) AS n_na_dis,
       count(*) - count(na) AS miss_na_dis
FROM work_dlab.t1_pf_v3;

\echo '=== A3) Admission sodium distribution and sampling time ==='
SELECT round(min(na_adm)::numeric,1) AS min_na,
       round(percentile_cont(0.25) WITHIN GROUP (ORDER BY na_adm)::numeric,1) AS p25,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY na_adm)::numeric,1) AS median,
       round(percentile_cont(0.75) WITHIN GROUP (ORDER BY na_adm)::numeric,1) AS p75,
       round(max(na_adm)::numeric,1) AS max_na,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY na_adm_hrs)::numeric,1) AS median_hrs
FROM work_dlab.t1_pf_v3
WHERE na_adm IS NOT NULL;

\echo '=== A4) Admission vs discharge sodium: correlation and difference ==='
SELECT count(*) AS n_pair,
       round(corr(na_adm, na)::numeric, 3) AS pearson_r,
       round(avg(na - na_adm)::numeric, 2) AS mean_delta,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY na - na_adm)::numeric, 2) AS median_delta,
       round(stddev(na - na_adm)::numeric, 2) AS sd_delta
FROM work_dlab.t1_pf_v3
WHERE na_adm IS NOT NULL AND na IS NOT NULL;

\echo '=== A5) Mean admission sodium by discharge-sodium band (check for a shared drift) ==='
SELECT band, count(*) AS n,
       round(avg(na_adm)::numeric, 1) AS mean_na_adm,
       round(avg(na)::numeric, 1)     AS mean_na_dis,
       round(avg(na - na_adm)::numeric, 2) AS mean_delta
FROM work_dlab.t1_pf_v3
WHERE na_adm IS NOT NULL
GROUP BY band ORDER BY band;

\echo '=== A6) Vasopressor and AKI coverage ==='
SELECT sum(CASE WHEN vaso_any THEN 1 ELSE 0 END) AS n_vaso,
       round(100.0*sum(CASE WHEN vaso_any THEN 1 ELSE 0 END)/count(*),1) AS pct_vaso,
       sum(CASE WHEN aki_max >= 1 THEN 1 ELSE 0 END) AS n_aki1,
       sum(CASE WHEN aki_max >= 2 THEN 1 ELSE 0 END) AS n_aki2,
       sum(CASE WHEN aki_max >= 3 THEN 1 ELSE 0 END) AS n_aki3
FROM work_dlab.t1_pf_v3;
