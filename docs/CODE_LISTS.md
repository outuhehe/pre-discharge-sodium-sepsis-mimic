# Laboratory code lists

The cohort reads six derived concept tables from the MIMIC Code Repository and
does not define sepsis, AKI, ventilation, RRT or vasopressors from raw ICD codes
here. What this package does define is the discharge-laboratory panel. The
identifiers below are the ones that appear in the SQL stages; labels are read from
`mimiciv_hosp.d_labitems` in MIMIC-IV v3.1, not typed from memory.

## Sodium and the primary exposure

| Itemid | Label in v3.1 | Where used |
|---|---|---|
| 50983 | Sodium | `11_dlab_dis_lab.sql`, `13_dlab_panel.sql`, `20_dlab_drop.sql`, `22_dlab_drop_audit.sql`, `27_dlab_adm_na.sql`, `28_dlab_methods.sql`, `36_dlab_null_valuenum.sql`, `61_dlab_measure_counts.sql`, `x0_na_traj.sql` |
| 52455 | Sodium, Whole Blood | `12_dlab_feed2.sql`, expanded blood-gas feed |
| 52623 | Sodium | `12_dlab_feed2.sql`, expanded chemistry feed |

The exposure is the last sodium in the 24 hours before discharge. Stage 11 takes
the last value per admission and item; stage 12 checks whether the newer feed
itemids add admissions; stage 13 builds the panel from the original and expanded
sets, with a plausibility window of 90 to 190 mmol/L.

## Chemistry panel used for covariates

| Itemid | Label in v3.1 | Role |
|---|---|---|
| 50912 | Creatinine | discharge creatinine, AKI staging input |
| 52546 | Creatinine | expanded chemistry feed |
| 52024 | Creatinine, Whole Blood | expanded blood-gas feed |
| 51006 | Urea Nitrogen | blood urea nitrogen covariate |
| 52647 | Urea Nitrogen | expanded chemistry feed |
| 50902 | Chloride | electrolyte panel |
| 52535 | Chloride | expanded chemistry feed |
| 52434 | Chloride, Whole Blood | expanded blood-gas feed |
| 50882 | Bicarbonate | electrolyte panel |
| 50868 | Anion Gap | electrolyte panel |
| 52500 | Anion Gap | expanded chemistry feed |
| 50862 | Albumin | chemistry panel |
| 53085 | Albumin | expanded chemistry feed |
| 52022 | Albumin, Blood | expanded feed |
| 50863 | Alkaline Phosphatase | liver panel |
| 53086 | Alkaline Phosphatase | expanded chemistry feed |
| 50861 | Alanine Aminotransferase (ALT) | liver panel |
| 53084 | Alanine Aminotransferase | expanded chemistry feed |
| 50885 | Bilirubin, Total | liver panel |
| 53089 | Bilirubin, Total | expanded chemistry feed |
| 50927 | Gamma Glutamyltransferase | liver panel |
| 53093 | Gamma Glutamyltranferase | expanded chemistry feed, label spelled as in v3.1 |
| 50893 | Calcium, Total | chemistry panel |
| 50813 | Lactate | chemistry panel |
| 52442 | Lactate | expanded feed |

## Haematology panel

| Itemid | Label in v3.1 | Role |
|---|---|---|
| 51222 | Hemoglobin | discharge haemoglobin covariate |
| 51640 | Hemoglobin | expanded feed |
| 51301 | White Blood Cells | white-cell covariate |
| 51755, 51756 | White Blood Cells | expanded chemistry feed |
| 51265 | Platelet Count | platelet covariate |
| 53189 | Platelet Count | expanded feed |
| 51256 | Neutrophils | differential |
| 53164 | Neutrophils | expanded feed |
| 51244 | Lymphocytes | differential |
| 51245 | Lymphocytes, Percent | differential |
| 53188 | Lymphocytes | expanded chemistry feed |

## What is not in this file

- ICD-9 or ICD-10 code lists for sepsis, AKI, ventilation, RRT or vasopressors:
  these arrive through `sepsis3`, `kdigo_stages`, `ventilation`, `rrt` and
  `vasoactive_agent`, built at the pinned `mimic-code` commit. The build commit and
  the regeneration check are documented in `PACKAGE_INFO.md`.
- Hospice discharges: excluded by the recorded discharge location and by the
  absence of a usable discharge time, not by an ICD code. The flow counts are in
  `out/t48_table1_ref.md` and Figure 2.
- Any itemid that appears only in a comment or in a provenance line of the
  dictionary; `docs/DATA_DICTIONARY.csv` records the definition line for each
  analysis variable.
