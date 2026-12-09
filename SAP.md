# Statistical Analysis Plan

**Study.** Discharge serum sodium and 30-day mortality after sepsis survival: a retrospective cohort study in MIMIC-IV v3.1.

**Plan version.** SAP-1, written 2026-12-07 from the analysis scripts as they stand at package B29 (manuscript B29). Data lock 2026-08-16. This document records what the code does; it is not a prospective registration.

**Where the plan lives.** Every threshold, band edge, path and covariate list is set in `R/00_config.R`. No downstream script writes a literal for any of them. Where this plan and the code disagree, the code is wrong and this plan is the specification.

---

## 1. Cohort

| Element | Definition |
|---|---|
| Source | MIMIC-IV v3.1, `mimiciv_hosp`, `mimiciv_icu`, `mimiciv_derived` |
| Base population | Adults, first ICU stay, Sepsis-3 positive (`mimiciv_derived.sepsis3`), discharged alive |
| Exposure availability | At least one serum sodium (item 50983) in the 24 hours ending at hospital discharge |
| Unit of analysis | Hospital admission; one patient contributes one admission (first) |
| Analytic cohort | 18,467 patients, 847 deaths within 30 days of discharge |
| Admission-level sample | 22,197 admissions, 1,102 events, used only for the clustered refit |
| Exclusions | Hospice discharge; in-hospital death; missing pre-discharge sodium (7,640 admissions) |

Exclusion counts are produced by `sql/31_dlab_flow.sql` and drawn in Figure 2. No exclusion is applied after the exposure is known.

## 2. Exposure

Last serum sodium measured in the window (discharge time - 24 h, discharge time], inclusive at both ends, taken from item 50983, restricted to 90-190 mmol/L and to mmol/L or mEq/L. Bands fixed a priori: `<136`, `136-138`, `139-141`, `142-145`, `>145`. Reference band `139-141`, chosen because it contains the spline nadir.

The 142 mmol/L lower edge of the exposed band is a decision, not a datum. It is stated in Methods and defended on three grounds (above the nadir; the 138-142 comparator belongs to earlier studies, not to physiology; the edge was fixed before the estimate). The comparative consequence is tested, not assumed: see sensitivity S4.

## 3. Outcome

All-cause death within 30 days after discharge, from `patients.dod` (registry linkage), defined as `dod > dischtime AND dod <= dischtime + 30 days`. Follow-up starts at discharge time, which is also the moment the exposure window closes, so no exposed follow-up precedes the exposure. Sensitivity outcomes: death at 90 days and 365 days (S6).

## 4. Covariates

Twelve, fixed before modelling: `anchor_age`, `gender_m`, `charlson`, `sofa_max`, `vent_invasive`, `vent_noninvasive`, `rrt_any`, `careunit_grp` (6 groups), `los_hosp`, `is_home`, `cr`, `hb`. No interaction terms, no splines on covariates, no stepwise selection. The adjusted model has 21 parameters; with 782 events the events-per-parameter ratio is 37.2.

## 5. Primary analysis

Logistic regression of 30-day death on sodium band, unadjusted and adjusted for all 11 covariates (discharge disposition withheld, see A3), complete cases (16,694 patients, 782 deaths, 1,773 removed for missing `cr` or `hb`). Reference band `138-141` in the primary analysis, with `139-141` carried as the companion frame. Reported as odds ratio with 95% Wald confidence interval. Two-sided alpha = 0.05. No multiplicity adjustment is applied to the primary estimate; the five bands are pre-specified, and one contrast (142-145 against the reference) is the hypothesis of interest.

The complete-case model is primary, not the multiply imputed one, so that imputation cannot manufacture the result. The imputed estimate is reported beside it.

## 6. Pre-specified sensitivity analyses

Each is directed at a named threat. All are listed here before the results are read.

| ID | Analysis | Threat it addresses |
|---|---|---|
| S1 | Multiple imputation of `cr` and `hb`, chained equations, predictive mean matching, m = 20, maxit = 5, outcome and all covariates in the imputation model; Rubin's rules | Complete-case selection |
| S1b | Same, with the outcome withheld from the imputation model | Imputation model borrowing the outcome |
| S2 | Admission-level refit (22,197 admissions; 20,183 complete), cluster-robust SE by patient | Discarded information from the first-admission restriction |
| S3 | Refit with discharge disposition | A covariate that may be a descendant of the exposure (A3) |
| S4 | Reference widened to 138-142; exposed range divided at 143-144 and >=145 | Comparator choice |
| S5 | Six subgroups with likelihood-ratio interaction tests (see Section 7) | Effect confined to a subgroup |
| S6 | Death at 90 and 365 days | Outcome window |
| S7 | Admission sodium added as a continuous covariate | Discharge value adds nothing to the value on arrival |
| S8 | Number of measurements added; highest value outside the last 24 h added | Monitoring intensity and earlier peaks |
| S9 | Stratified by admission sodium (<135, 135-145, >145); by whether >145 occurred during the stay; restricted to patients whose sodium stayed within 135-145 | Sodium trajectory |
| S10 | Ordinal band term; per-mmol/L slopes below 140, at or above 140, and within 142-145 | Dose-response shape |
| S11 | Calendar-period split (2008-2013, 2014-2022) with interaction test | Single-era artefact |
| S12 | eICU-CRD v2.0, coded sepsis, last sodium before ICU discharge, 28-day in-hospital death | Single-database artefact |
| S13 | Benjamini-Hochberg correction over the ten tests supporting the two claims, widened to forty | Multiplicity of the supporting tests |
| S14 | E-values for the main and split estimates | Unmeasured confounding |
| S16 | Delta adjustment of the imputed `hb` among exposed patients whose value was missing, shifted -3 to +1 SD (SD 1.71 g/dL) | Departure from missing-at-random acting on the covariate with the largest fraction of missing information |
| S15 | Missing covariate values replaced by normal values (creatinine 0.9 mg/dL, haemoglobin 13.5 g/dL), fitted separately and together | The missing-at-random claim; absence of a value read as a normal value |

Band estimates are also expressed as absolute risk differences with Newcombe intervals, checked against a 4,000-resample bootstrap. Absolute risks are unadjusted and are not causal contrasts.

## 7. Subgroups and their pre-specified status

All six were defined before analysis and are entered as a single interaction model per subgroup.

| Subgroup | Definition | Status |
|---|---|---|
| Age | `anchor_age >= 65` | Pre-specified |
| Sex | Male vs female | Pre-specified |
| Discharge disposition | Home or home health vs other | Pre-specified |
| Severity | `sofa_max >= 8` | Pre-specified |
| Acute kidney injury | KDIGO stage `>= 2` | Pre-specified |
| Vasopressor use | Any vasopressor during the ICU stay | Pre-specified |

Interaction is tested by likelihood ratio. Subgroup estimates are reported as exploratory in the sense that no subgroup was powered for a separate hypothesis, and no multiplicity correction is applied within the six tests.

**Not pre-specified.** The division of 142-145 into 142-143 and 144-145 was made after the primary estimate was fixed, in response to a published 144 mmol/L threshold, and is reported as post hoc. The composite of death or readmission was analysed as a secondary outcome after the readmission result was known. Neither is presented as a confirmatory test. The decision to narrow the reference to 138-141 was taken during the analysis for the reason given in Section 2 and is reported as a sensitivity, not as a second primary analysis.

## 8. Secondary outcome

Composite of death or readmission within 30 days; readmission alone by Fine-Gray subdistribution hazard with death as competing event; cumulative incidence by Aalen-Johansen. The subdistribution model uses the 16,694 complete cases (3,644 readmissions, 515 competing deaths); cumulative incidence uses all 18,467. The two denominators differ by design and are not reconciled.

## 9. Missing data

`cr` missing in 190 (1.03%), `hb` in 1,695 (9.18%), overlap 112, union 1,773 (9.60%). Missingness is handled as missing at random conditional on the imputation model; the assumption cannot be tested in these data and is stated as a limitation. Complete-case and imputed estimates (1.43 and 1.47) are both reported, with the complete-case model primary. Missingness in the exposure is not imputed: an admission without a pre-discharge sodium has no band and is excluded, and the direction of that exclusion is bounded by the baseline comparison in Results.

Three additions made after the first audit, all reported in the manuscript as counts rather than as verdicts:

- The 1,773 removed and the 16,694 retained are compared on ten baseline variables and the five bands (Supplementary Table S9). The two groups differ in severity, not in size: invasive ventilation 61.0% against 52.5%, renal replacement therapy 4.2% against 7.7%, 30-day death 3.7% against 4.7%.
- The fraction of missing information is 0.095 at its maximum, for `hb`; no covariate exceeds 0.3 and none exceeds 0.5.
- A delta-adjusted fit (S16) shifts the imputed `hb` of the 326 exposed patients whose value was missing by up to three standard deviations in either direction. The 142-145 estimate ranges from 1.422 to 1.491 across the nine shifts, the smallest lower confidence limit is 1.142, and no shift within the grid reaches unity, so the tipping point lies outside a range wider than the observed interquartile range of `hb` (8.60 to 10.90 g/dL). Output `out/r52_hb_delta.csv` and `out/r52_hb_delta_meta.txt`.
- A missing-as-normal fit (S15) replaces missing values with 0.9 mg/dL creatinine and 13.5 g/dL haemoglobin rather than imputing them. These are stated assumptions about the unmeasured value, not estimates, and the fit exists to show how far the estimate moves when the assumption is made in the least favourable direction for the missing-at-random claim.

## 10. Software and reproducibility

R 4.6.1 (`rms`, `mice`, `sandwich`, `lmtest`, `data.table`, `survival`, `cmprsk`), PostgreSQL 17. Seeds fixed at 20261206 for imputation, bootstrap and the DCA, and `RNGkind` set explicitly at the top of every script that draws. `R/00_run_all.R` runs the 60 stages in order; assertion stages 63-70 must all exit 0 before any number is read into the manuscript. `tests/testthat/` re-checks the panel's row count, uniqueness, band domain, covariate ranges, parameter count and the main estimate independently of the pipeline.

## 11. What this plan does not do

No prediction model, no risk score, no threshold, no treatment effect. The DCA in the supplementary material is a descriptive supplement attached to the band model and carries no claim of clinical utility. Association, discrimination and utility are kept as three separate rungs, and no result here is promoted from one to the next.

## 12. Decision log

| Date | Decision | Consequence |
|---|---|---|
| 2026-08-16 | Data lock | No data refresh after this date |
| 2026-12-06 | Seed unified at 20261206; cr <= 0 values corrected rather than patients dropped | 18,277 creatinine-available patients |
| 2026-12-07 | Imputation without the outcome added as S1b | 1.472 (1.184-1.830) against 1.472 (1.184-1.829) |
| 2026-12-07 | Plan written down as this document | E-12, E-13, E-25 closed on the document side |
| 2026-12-07 | Missing-as-normal fit added as S15; removed-versus-retained table added as Supplementary Table S9 | D-08, D-10 closed on the evidence side |
| 2026-12-07 | Subgroup estimates labelled exploratory in the text; interaction tests still reported | E-28 closed by statement, not by dropping the tests |
| 2026-12-07 | Reverse selection order quantified (7,010 of 18,467 patients would move) but the cohort not rebuilt | B-31 answered as a bound; no estimate changes |
| 2026-12-07 | Delta adjustment added as S16 after the audit, labelled post hoc | D-04 closed; 142-145 ranges 1.422 to 1.491, no interval reaches unity |
| 2026-12-07 | Complete-case exit added as step 6 of the flow diagram | D-11 closed; figure, Methods and Table S9 now share one count |
| 2026-12-07 | Environment pinned in `env/renv.lock` (120 packages, R 4.6.1; cowplot 1.2.0 added in the 2026-12-09 one-click pass) after the manuscript froze | A-24 closed; no estimate touched, lock versions equal the library that produced them |
| 2026-12-07 | Synthetic panel added in `synth/` to exercise the R stages without a credential | A-20 closed; demonstrates the code path only, no claim about the estimate |

## 10. Amendments after the first draft

**A1 (reference band).** The primary comparator moved from `139-141` to `138-141`
because that band spans the spline nadir in these data and stops below the upper bound
of the 138-142 comparator used by the two largest prior studies. Because the choice was
made on the same data, it is treated as exploratory: every main contrast is also
reported against `139-141`, and the two frames appear together in the abstract and in
Table 2. Any future analysis of these data should pre-specify the comparator.

**A2 (post hoc split).** The division of 142-145 at 144 was made after the primary
estimate was fixed. It spends 20 parameters on 83 events, 4.2 events per parameter, and
is reported as exploratory; the band estimate remains the estimate of record.

**A3 (covariate set).** Discharge disposition was removed from the primary model, from
12 covariates to 11. A clinician who sees an abnormal sodium may delay discharge or
choose a facility, so the variable is a descendant of the exposure rather than a
confounder. The fit that includes it is reported (band estimate 1.38 against 1.45) so
the choice can be read rather than assumed. Subgroup results that condition on
disposition are descriptive for the same reason.

**A4 (arithmetic correction).** The home-only sensitivity is 9,035 patients, 164 deaths,
1,309 patients and 21 deaths in the band, an unadjusted odds ratio of 1.55 (0.92-2.64)
with 7.8 events per parameter. An earlier draft carried 234 deaths and 1.67; those
values were wrong and are withdrawn.
