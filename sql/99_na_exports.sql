-- 99_na_exports.sql : export the three patient-level extracts consumed by R/99_imitate.R
-- Regenerable locally from the locked cohort; these csvs are NOT redistributed (PhysioNet DUA).
COPY (SELECT * FROM work_dlab.adm_na) TO 'out/99_adm_na.csv' (FORMAT CSV, HEADER true);
COPY (SELECT * FROM work_b86.na_d3) TO 'out/99_na_d3.csv' (FORMAT CSV, HEADER true);
COPY (SELECT * FROM work_dlab.na_hosp) TO 'out/99_na_hosp.csv' (FORMAT CSV, HEADER true);
