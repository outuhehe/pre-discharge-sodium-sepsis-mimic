-- 23_dlab_export.sql
-- Purpose: consistency checks before export only (the actual \copy runs once, in its own -c invocation, by discipline)

SELECT 't1_pf' AS t, count(*) AS rows, sum(death30) AS d30 FROM work_dlab.t1_pf
UNION ALL
SELECT 'na_drop2', count(*), sum(death30) FROM work_dlab.na_drop2;

SELECT table_name, string_agg(column_name, ', ' ORDER BY ordinal_position) AS cols
FROM information_schema.columns
WHERE table_schema = 'work_dlab' AND table_name IN ('t1_pf','na_drop2')
GROUP BY table_name;
-- ============================================================
-- Export block (v2, 2026-12-07)
-- Discipline: the \copy statements live in the package and are no longer run by hand
-- Delimiter: comma (FORMAT csv)
-- NULL   : written as an empty field (NULL ''); the R side uses fread(na.strings=c('','NA','NULL'))
-- Row order: ORDER BY hadm_id (an integer column), never a text column, so collation cannot affect the output
-- Path   : relative to the runner working directory, so it must run from the package root
-- Column order: 19 columns listed explicitly, no SELECT *, so the physical table order does not matter
-- ============================================================

COPY (SELECT hadm_id, subject_id, death30, band, is_home, discharge_location, anchor_age, gender, sofa_max, los_hosp, los_icu, cr, hb, na, bun, first_careunit, charlson, vent_invasive, vent_noninvasive, rrt_any FROM work_dlab.t1_pf ORDER BY hadm_id) TO 'out/t1_pf.csv' (FORMAT CSV, HEADER true);


COPY (SELECT hadm_id, subject_id, death30, band, is_home, na_dis, na_peak, peak_time, na_dis_time, gap_hours, drop_na FROM work_dlab.na_drop2 ORDER BY hadm_id) TO 'out/na_drop2.csv' (FORMAT CSV, HEADER true);

