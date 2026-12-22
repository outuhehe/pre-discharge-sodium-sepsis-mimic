-- b33_aki_fix_export.sql -- recompute aki_max from regen_derived.kdigo_stages and export the comparison panel
-- Definitions identical to sql/10_dlab_base.sql: first ICU stay (rn=1 by intime), max(aki_stage), missing records filled with 0
SET client_min_messages = notice;

DROP TABLE IF EXISTS work_dlab.b33_aki_fix;
CREATE TABLE work_dlab.b33_aki_fix AS
WITH f AS (
  SELECT hadm_id, stay_id,
         ROW_NUMBER() OVER (PARTITION BY hadm_id ORDER BY intime) AS rn
  FROM mimiciv_icu.icustays
),
a AS (
  SELECT stay_id, max(aki_stage) AS aki_max
  FROM regen_derived.kdigo_stages
  GROUP BY stay_id
)
SELECT f.hadm_id, COALESCE(a.aki_max, 0) AS aki_max_fix
FROM f JOIN a ON a.stay_id = f.stay_id
WHERE f.rn = 1;

CREATE INDEX ix_b33_aki_fix ON work_dlab.b33_aki_fix (hadm_id);

\echo '=== 1) Coverage and change ==='
SELECT count(*) AS panel_rows,
       count(x.hadm_id) AS matched,
       count(*) FILTER (WHERE x.aki_max_fix IS DISTINCT FROM p.aki_max) AS changed_aki_max,
       count(*) FILTER (WHERE (x.aki_max_fix >= 2) IS DISTINCT FROM (p.aki_max >= 2)) AS crossed_aki2
FROM work_dlab.t1_pf_v3 p
LEFT JOIN work_dlab.b33_aki_fix x USING (hadm_id);

\echo '=== 2) Direction of change ==='
SELECT p.aki_max AS old_aki_max, x.aki_max_fix AS new_aki_max, count(*) AS n
FROM work_dlab.t1_pf_v3 p
JOIN work_dlab.b33_aki_fix x USING (hadm_id)
WHERE x.aki_max_fix IS DISTINCT FROM p.aki_max
GROUP BY 1,2 ORDER BY n DESC;

\echo '=== 3) Export the comparison panel ==='
\copy (SELECT p.hadm_id, p.subject_id, p.death30, p.band, p.is_home, p.anchor_age, p.gender, p.sofa_max, p.los_hosp, p.los_icu, p.cr, p.hb, p.na, p.na_adm, p.na_adm_hrs, p.first_careunit, p.charlson, p.vent_invasive, p.vent_noninvasive, p.rrt_any, COALESCE(x.aki_max_fix, p.aki_max) AS aki_max, p.vaso_any FROM work_dlab.t1_pf_v3 p LEFT JOIN work_dlab.b33_aki_fix x USING (hadm_id) ORDER BY p.hadm_id) TO 'out/t1_pf_v3_akifix.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
