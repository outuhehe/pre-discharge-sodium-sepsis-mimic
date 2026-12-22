-- b33_aki_fix_export2.sql -- corrected aki_max for the admission-level panel t1_pa_full
SET client_min_messages = notice;

\echo '=== Coverage and change (admission level) ==='
SELECT count(*) AS rows,
       count(x.hadm_id) AS matched,
       count(*) FILTER (WHERE x.aki_max_fix IS DISTINCT FROM p.aki_max) AS changed
FROM work_dlab.panel p
LEFT JOIN work_dlab.b33_aki_fix x USING (hadm_id)
WHERE p.sepsis3 AND p.discharge_location <> 'HOSPICE';

\copy (SELECT p.hadm_id, p.subject_id, p.death30, p.na, p.anchor_age, p.gender, p.sofa_max, p.los_hosp, p.discharge_location, p.cr, p.hb, COALESCE(x.aki_max_fix, p.aki_max) AS aki_max FROM work_dlab.panel p LEFT JOIN work_dlab.b33_aki_fix x USING (hadm_id) WHERE p.sepsis3 AND p.discharge_location <> 'HOSPICE' ORDER BY p.hadm_id) TO 'out/t1_pa_full_akifix.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
