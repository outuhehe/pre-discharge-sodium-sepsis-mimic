# Data availability

This archive contains analysis code, documentation and the manuscript text. It
contains no patient-level data, no derived panels and no database exports.

MIMIC-IV version 3.1 is available from PhysioNet:

https://physionet.org/content/mimiciv/3.1/

eICU Collaborative Research Database version 2.0 is available from PhysioNet:

https://physionet.org/content/eicu-crd/2.0/

Access to both is restricted to credentialed researchers who complete the required
training and sign the applicable data use agreements. The authors are not permitted
to redistribute patient-level source or derived data. A reader must obtain their
own authorized access before running the cohort-construction stages.

The six derived concept tables read by the chain (`sepsis3`, `kdigo_stages`,
`charlson`, `ventilation`, `rrt`, `vasoactive_agent`) are built from the MIMIC Code
Repository at commit `303d26c623dcc9c49cc0f204468d4acc2f063797` and are subject to
the same access conditions. The two working schemas the SQL stages create
(`work_dlab`, `work_eicu_na`) hold patient-level intermediates and must remain
local.

Any table, figure or number in the manuscript is an aggregate. The files under
`out/` that a run produces restate patient-level rows and are excluded from the
archive for that reason.
