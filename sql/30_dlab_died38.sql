\pset pager off
SET search_path TO mimiciv_hosp, mimiciv_icu, public;

DROP TABLE IF EXISTS work_dlab.t1_died38;
CREATE TABLE work_dlab.t1_died38 AS
SELECT a.hadm_id,
       a.subject_id,
       a.dischtime,
       p.dod,
       (p.dod::date - a.dischtime::date) AS dod_minus_disch_days
FROM mimiciv_hosp.admissions a
JOIN mimiciv_hosp.patients p USING (subject_id)
WHERE a.discharge_location = 'DIED'
  AND a.hospital_expire_flag = 0
  AND a.deathtime IS NULL
  AND p.dod IS NOT NULL
  AND p.dod::date = a.dischtime::date;

SELECT count(*) AS n_total,
       count(*) FILTER (WHERE dod_minus_disch_days = 0) AS n_same_day,
       count(*) FILTER (WHERE dod_minus_disch_days > 0) AS n_later
FROM work_dlab.t1_died38;

\copy (SELECT hadm_id, subject_id, dod_minus_disch_days FROM work_dlab.t1_died38 ORDER BY hadm_id) TO 'out/t1_died38.csv' WITH (FORMAT csv, HEADER true)
