# Pre-discharge serum sodium and post-discharge mortality among sepsis survivors: a retrospective cohort study in MIMIC-IV and eICU-CRD

Qi Yang, MM

Department of Critical Care Medicine, Neijiang Hospital of Traditional Chinese Medicine, Neijiang, Sichuan, China

Corresponding author: Qi Yang, MM

Email: 1451559143@qq.com; ORCID: 0009-0003-2655-8483

Running title: Pre-discharge sodium in sepsis survivors

Word count: Abstract: 348 words; main text: 5416 words (excluding tables, figure legends, and references). Number of figures: 6. Number of tables: 7.


# Abstract

Background: Optimal serum sodium before hospital discharge among sepsis survivors is unclear. We assessed 30-day post-discharge mortality by pre-discharge serum sodium in two critical care databases.

Methods: This retrospective cohort study used MIMIC-IV version 3.1 as the primary database and eICU-CRD version 2.0 for direction consistency. The primary cohort included adults who survived a septic ICU admission to hospital discharge. The last serum sodium in the 24 hours before discharge was categorized as <136, 136–137, 138–141, 142–145, and >145 mmol/L. The 138–141 mmol/L band was used as the reference because it contained the observed spline nadir, and this choice was data-derived. Outcomes were death within 30 days after hospital discharge in MIMIC-IV and in-hospital death within 28 days after ICU discharge in eICU-CRD. Adjusted analyses used complete cases (16,694 patients and 782 deaths in MIMIC-IV; 6,700 patients, 363 deaths and 177 hospitals in eICU-CRD). Adjusted odds ratios (ORs) were estimated with logistic regression, shape with a four-knot restricted cubic spline, and incremental discrimination with nested models and 10-fold cross-validation.

Results: Of 18,467 patients, 847 (4.6%) died within 30 days; adjusted analyses used 16,694 patients with complete covariates and 782 deaths. The association was U-shaped, with a nadir at 139.4 mmol/L. Compared with 138–141 mmol/L, adjusted ORs were 1.78 (95% CI 1.46–2.17) for <136, 1.45 (1.17–1.79) for 142–145, and 3.30 (2.47–4.40) for >145 mmol/L; the 136–137 band was not significant (1.20, 0.95–1.51). The >145 versus <136 OR was 1.85 (1.38–2.50). Adding sodium increased the C-statistic from 0.754 to 0.764 (ΔC 0.010, 0.004–0.015, P = 0.001), and to 0.771 with a spline (ΔC 0.017, 0.009–0.024, P < 0.001); cross-validated ΔC was 0.009 and 0.017. In eICU-CRD (7,619 patients, 405 deaths, 192 hospitals; 6,700 patients, 363 deaths, 177 hospitals with complete covariates), the 142–145 OR was 1.37 (1.06–1.77) and the C-statistic rose from 0.731 to 0.744 (ΔC 0.013, 0.003–0.022, P = 0.008; hospital-cluster bootstrap 95% CI 0.005–0.025).

Conclusions: Pre-discharge sodium of 138–141 mmol/L was associated with the lowest mortality in this cohort, although the reference band was data-derived. Both low and high sodium were associated with higher mortality, more prominently hypernatraemia. Sodium added small prognostic information beyond the 11 measured covariates in MIMIC-IV, with direction consistency in eICU-CRD; discrimination increments were small and were not externally validated.

Keywords: sepsis; serum sodium; hypernatraemia; post-discharge mortality; critical care; MIMIC-IV


# Background

Sepsis survivors remain at risk of death after discharge. A systematic review reported mortality of 15.0% at one month and 42.3% at five years [1], and a population-based cohort found mortality elevated for two years [2]. Serum sodium, the major cation of the extracellular fluid, is routinely measured during critical illness, and dysnatraemia is among the most common electrolyte disorders in hospitalised and ICU patients [3-6]. At discharge, the information available to the treating team is the discharge summary, prescriptions, and the last laboratory results, sodium among them.

Several investigators have demonstrated the impact of dysnatraemia on clinical outcomes. In sepsis, Alpar and colleagues found a U-shaped association between sodium at emergency department presentation and 30-day mortality against 135 to 145 mmol/L [7], and a secondary analysis of MIMIC-IV found 28-day risk rising with each mmol/L above 140 [8]. Large ICU and hospital studies observed the same pattern at admission or during hospital stay, with excess risk at both ends of the distribution [3-6]. The most favourable survival sat near 138 to 142 mmol/L in cohorts using that band as the comparator [9,10]. In a neurologic ICU cohort, only severe hypernatraemia remained independently associated with death [11].

Most of these studies measured sodium while acute illness was evolving. Sodium at discharge has also been studied. Purtle and colleagues established the time point [12], Boland and colleagues applied it in intracerebral haemorrhage [13], Pehkonen and colleagues used 144 mmol/L or above in older hip fracture patients [14], and the sodium to chloride ratio at discharge was associated with one-year mortality after acute heart failure [15]. The largest discharge cohort drew on unselected admissions [16] rather than sepsis, and its comparator of 138 to 142 mmol/L contains 142 mmol/L, the value the present analysis treats as exposed [9,16]. Whether the last sodium before discharge carries prognostic information among sepsis survivors, beyond the 11 measured covariates, has not been established.

Therefore, we aimed to assess 30-day post-discharge mortality based on the last serum sodium before discharge among adults who survived a septic ICU admission, using the first sepsis hospitalisation of each patient. We hypothesised that sodium outside 138 to 141 mmol/L, and in particular 142 to 145 mmol/L, would be associated with higher 30-day post-discharge mortality, and that the upper-band estimate would survive adjustment for the 11 measured covariates. We described the shape of the association, tested the stability of the estimate under alternative reference bands and outcome windows, and checked whether the upper-end direction was consistent in a second critical care database.


# Methods

We performed a retrospective cohort study of 18,467 adults who survived a septic ICU admission to hospital discharge in MIMIC-IV, with a direction check in eICU-CRD. The objective was to test whether the last serum sodium before discharge carries prognostic information beyond the 11 measured covariates, and to quantify the size of any increment in discrimination.


## Data source and setting

We used MIMIC-IV version 3.1 (extracted on 7 December 2026), a de-identified database of 546,028 hospital admissions to a tertiary academic medical centre in Boston between 2008 and 2022 [17]. eICU-CRD version 2.0 is a multicentre database of 200,859 ICU stays in the United States in 2014 and 2015 [18]. The databases were analysed separately, with no person-level or hospital-level linkage. The author had full access to the source data and performed all extraction, cleaning, and analysis under the PhysioNet training and data use agreement. Both databases were de-identified at extraction.

Laboratory values outside prespecified ranges were set to missing rather than used to exclude patients, and sodium in mEq/L was treated as equivalent to mmol/L.


## Study population

The base population comprised admissions of patients aged 18 years or older with at least one ICU stay. We kept the first ICU stay of each hospitalisation and excluded admissions that ended in death. Discharge to hospice was removed after sepsis ascertainment, because death after a hospice discharge reflects a decision about goals of care. Sepsis was identified by the Sepsis-3 criteria in the MIMIC-IV derived concepts [19]. No patient was excluded on the basis of prognosis or illness severity at discharge.

Of 85,242 admissions with a first ICU stay in an adult, 9,476 died before discharge or had no usable discharge time, and 31,116 met Sepsis-3. A further 1,279 hospice discharges were removed, and 7,640 admissions had no sodium measurement in the 24 hours before discharge. Keeping the first eligible hospitalisation left 18,467 patients with 847 deaths within 30 days (4.6%). Figure 1A shows the flow.


## Exposure of interest

Serum sodium was taken from laboratory item 50983, labelled Sodium with fluid blood and category chemistry. The exposure was the last value measured between 24 hours before hospital discharge and discharge, because the question concerns the sodium state at discharge. The median interval was 10.0 hours (IQR 8.1 to 11.9), and 76.5% of patients were sampled within 12 hours. Admission sodium was the first value measured within 24 hours of hospital admission, using the same laboratory item; it was available in 17,930 patients and served only the stratified and acquisition analyses.

Sodium was grouped as below 136, 136 to 137, 138 to 141, 142 to 145, and above 145 mmol/L. The 138 to 141 mmol/L band was chosen as the reference because it contained the fitted spline nadir at 139.4 mmol/L; this choice was data-derived rather than specified before analysis.

The reference band stops below 142 mmol/L, the upper bound of the 138 to 142 comparator used in the two largest studies [9,16]. Because the reference was chosen after inspecting the fitted curve, the main contrasts are also reported against 139 to 141 mmol/L, and the 143 to 145 re-cut uses 138 to 142 mmol/L as its comparator. These alternative frames should be read as post hoc sensitivity analyses.

The band above 145 mmol/L follows the usual definition of hypernatraemia and was kept separate from 142 to 145 mmol/L. This threshold matches the discharge hypernatraemia definition used by Boland and colleagues [13].


## Outcomes and follow-up

The outcome was all-cause death within 30 days after discharge, defined as a recorded death date later than the discharge date and no more than 30 days after it. Deaths recorded on the discharge date were excluded from the primary outcome because the outcome required a post-discharge interval; 38 such records were reclassified as deaths in a sensitivity analysis. The date came from the patients table, which MIMIC-IV fills from state registry linkage. Follow-up began at discharge, and the exposure window closed at the same moment, so the comparison carries no immortal time. Vital status after discharge came from state death registry linkage, and readmissions were captured only within the same hospital system. Survivors were censored at 30 days in the survival curves, and unadjusted survival by band was compared with the log-rank test (Figure 2).


## Covariates

Twelve covariates were considered before modelling. The clinical covariates were age, sex, Charlson comorbidity index, maximum Sequential Organ Failure Assessment score during the ICU stay, and type of ICU (six groups). The support covariates were invasive and non-invasive ventilation, renal replacement therapy, and length of hospital stay. The discharge covariates were disposition, creatinine, and haemoglobin. Eleven entered the model.

Discharge disposition was withheld from the primary model because a clinician who sees an abnormal sodium may delay discharge or send the patient to a facility. That makes the variable a descendant of the exposure, so the fit that includes it is reported as a sensitivity analysis in Supplementary Table S5. ICU length of stay was not entered because it is downstream of the acute course and collinear with hospital length of stay. Charlson came from the MIMIC-IV derived table, which maps ICD-9 and ICD-10 codes onto one comorbidity set; age entered as anchor_age; SOFA used the lowest Glasgow Coma Scale in the window.


## Statistical analysis

Between-band differences in baseline characteristics were tested with Kruskal-Wallis or chi-square tests and are reported descriptively, without correction for multiplicity. Continuous variables are reported as median with interquartile range, and categorical variables as count with percentage. The association between sodium band and 30-day mortality was estimated by logistic regression, first unadjusted and then adjusted for all 11 covariates, against 138 to 141 mmol/L. An estimate that persists after adjustment indicates an association not explained by the measured covariates. The size of the discrimination increment is quantified below. A restricted cubic spline with four knots referenced at 140 mmol/L characterised the shape. Complete-case analysis removed 1,773 patients (9.60%), leaving 16,694 patients and 782 deaths; missingness was confined to discharge creatinine and haemoglobin. The primary model was an association model that did not include discharge disposition; a sensitivity model added discharge disposition on the same complete-case cohort.

Further fits re-cut the exposed range at 143 to 145 mmol/L to match the comparator of the largest discharge cohort, estimated six subgroups, and refitted the model with death at 90 and 365 days. Discharge blood urea nitrogen, and its ratio to creatinine, were added to the main model as checks on volume depletion. All subgroup analyses were exploratory.

Three further analyses followed the discharge-sodium literature. Patients were stratified by admission sodium (137 or less, 138 to 142, 143 or more mmol/L), the band model was refitted within each stratum, and the band-by-stratum interaction was tested by a likelihood-ratio test. Acquisition origin used the definitions of the largest hospital-acquired hypernatraemia cohort. Normal sodium required admission and all in-hospital values within 138 to 142 mmol/L. Community-acquired hypernatraemia required admission sodium of 143 mmol/L or more, and hospital-acquired hypernatraemia required admission sodium of 138 to 142 mmol/L with any in-hospital value of 143 mmol/L or more. This analysis was restricted to admission sodium of 138 mmol/L or more. Among community-acquired patients, the last sodium within 72 hours of admission defined correction by hospital day 3 as persistent (143 or more), optimal (138 to 142), or over-corrected (137 or less mmol/L). All three analyses used the same eleven covariates and are exploratory.

No a priori power calculation was performed because the cohort size was fixed by the source databases. Precision is therefore expressed as 95% confidence intervals. The primary interval of 1.17 to 1.79 spans the effect sizes compatible with these data, and every incremental gain is reported with a DeLong interval rather than as a point claim. For eICU-CRD, where DeLong intervals treat patients as independent, a hospital-cluster bootstrap interval was also computed.

Incremental value was assessed in the complete-case cohort of 16,694 patients. Nested logistic models held the 11 covariates constant and added sodium as the five-level band or as a four-knot restricted cubic spline. Discrimination was read as the C-statistic, and the difference between nested models (ΔC) was tested with the DeLong method [20]. Model calibration and optimism were assessed by 10-fold cross-validation with calibration slope, calibration intercept, and Brier score. All estimates came from the same covariates and the same cohort as the main model, so the comparison isolates what sodium adds. The same nested model was refitted in the 6,700 eICU-CRD patients with complete covariates; a hospital-cluster bootstrap with 500 resamples provided a sensitivity interval for ΔC.

The eICU-CRD analysis used version 2.0 [18]. Sepsis was defined by ICD-9 codes 038, 99591, 99592, or 78552. The exposure was the last sodium in the 24 hours before ICU discharge, and the outcome was death in hospital within 28 days. Complete covariate data were available for 6,700 patients (363 deaths) in 177 of the 192 hospitals; 919 patients (12.1%) with missing APACHE IV acute physiology scores were excluded from the primary adjusted model and were addressed in sensitivity analyses that used imputation or a hospital random intercept. The primary model was adjusted for age, sex, APACHE IV acute physiology score, and ICU length of stay, with errors clustered by hospital.

This analysis changes the sepsis definition, landmark, outcome, and adjustment set, so it tests the direction of the upper part of the curve rather than the size of the estimate. Details are in the Supplementary Methods.

Analyses used R 4.6.1 with sandwich, lmtest, pROC, and data.table, and PostgreSQL 17 for extraction. Two-sided P values below 0.05 were considered significant. The 138 to 141 mmol/L reference was data-derived; the primary estimate was not adjusted for multiplicity, and subgroup tests are exploratory.

This report follows the RECORD statement, which extends STROBE for routinely collected health data [21]. The Supplementary Methods, Tables S1 to S7, and Figures S1 and S2 are in Additional file 1, the STROBE checklist in Additional file 2, the analysis code in Additional file 3, and the RECORD checklist in Additional file 4. No analysis was preregistered.


# Results


## Clinical characteristics

A total of 18,467 eligible patients were studied. Median age was 66 years (IQR 55 to 77), and 58.6% were male. Mean admission sodium was 138.3 ± 5.3 mmol/L (17,930 patients) and mean pre-discharge sodium 138.5 ± 3.9 mmol/L. Pre-discharge sodium of <136, 136-137, 138-141, 142-145, and >145 mmol/L was seen in 20.8%, 18.1%, 41.0%, 16.8%, and 3.3% of enrolled patients, respectively. Table 1 shows the clinical characteristics based on the pre-discharge sodium band; patients in the upper bands were older and less often discharged home. Cohort selection is shown in Figure 1A, and missingness at each step is described in Supplementary Table S2.


## Pre-discharge serum sodium and 30-day post-discharge mortality

Of 18,467 patients, 847 (4.6%) died within 30 days after hospital discharge. As shown in Figure 3, there was a U-shaped association between pre-discharge serum sodium and 30-day mortality, with the nadir at 139.4 mmol/L. The estimated 30-day mortality in the Kaplan-Meier plot was 5.7% in <136, 3.6% in 136-137, 3.3% in 138-141, 5.8% in 142-145, and 13.2% in >145 mmol/L (log-rank P < 0.001) (Table 2 and Figure 2).

When adjusting for potential confounders, the adjusted OR was 1.45 (95% CI 1.17 to 1.79) for 142-145 mmol/L and 3.30 (2.47 to 4.40) for >145 mmol/L, compared with 138-141 mmol/L; the 136-137 band did not reach significance (Table 2). The >145 estimate also exceeded the <136 estimate in a direct contrast (OR 1.85, 95% CI 1.38 to 2.50, P < 0.001). The crude OR for 142-145 mmol/L was 1.80 (1.48 to 2.19), and adjustment lowered it by 19%, leaving an association not explained by the 11 measured covariates. In a sensitivity model that added discharge disposition, the 142-145 estimate was 1.38 (1.12 to 1.71) (Supplementary Table S5).

The non-linear component of the spline was strong (chi-square 148.91, 2 degrees of freedom, P < 0.0001). Relative to 140 mmol/L, the fitted OR was 2.14 at 145 mmol/L and 6.05 at 150 mmol/L (Figure 3).


## Post hoc split of the exposed band

A post hoc split at 144 mmol/L separated 142 to 143 from 144 to 145 mmol/L. The adjusted OR for 142 to 143 mmol/L was 1.18 (0.91 to 1.53), and the OR for 144 to 145 mmol/L was 1.96 (1.48 to 2.58).

When the two sub-bands were set against each other in the same model, the ratio of the 144 to 145 estimate to the 142 to 143 estimate was 1.67 (1.20 to 2.32). P = 0.002. The split model used 21 parameters for 782 deaths (37.2 events per parameter), and the 144 to 145 mmol/L cell contained 83 deaths.


## Alternative reference frame

The contrast was also estimated against 139 to 141 mmol/L. That frame moves the reference upward and leaves 138 mmol/L in the 136 to 138 mmol/L lower band.

In that frame, the OR for 142 to 145 mmol/L was 1.48 (1.18 to 1.86), and for above 145 mmol/L it was 3.37 (2.50 to 4.54). For below 136 mmol/L the OR was 1.82 (1.46 to 2.26), and for 136 to 138 mmol/L it was 1.17 (0.94 to 1.45). The post hoc split gave 1.20 (0.91 to 1.58) and 2.00 (1.50 to 2.67). The 142 to 145 mmol/L estimates in the two frames differed by 0.03.


## Sensitivity analyses and subgroups

When the outcome window was extended to 90 days, with 1,760 deaths, the 142-145 estimate was 1.37 (1.18 to 1.59); at 365 days, with 3,496 deaths, the estimate was 1.32 (1.18 to 1.48). With a reference of 138 to 142 mmol/L, the 143 to 145 estimate was 1.62 (1.29 to 2.04) and the >145 estimate was 2.99 (2.25 to 3.97). Reclassifying 38 records with a death date equal to the discharge date moved the 142-145 estimate to 1.48 (1.18 to 1.85). The sensitivity analyses are shown in Figure 4.

The estimates for 142 to 145 mmol/L were similar in direction across the six subgroups (Figure 5). The female estimate was lower than the male estimate, and its interval included 1, while the two age strata overlapped. Likelihood ratio tests gave no evidence of modification by age (P = 0.94), sex (P = 0.24), SOFA score (P = 0.11), or acute kidney injury stage (P = 0.08). Vasopressor use gave a borderline signal (P = 0.046), and discharge disposition modified the estimate (P < 0.001).


## Pre-discharge sodium and death after ICU discharge in eICU-CRD

In eICU-CRD, 7,619 patients met the modified definition. Of these, 405 (5.3%) died in hospital within 28 days after ICU discharge (Table 3 and Figure 1B). Baseline characteristics are shown in Supplementary Table S3. Complete covariate data were available for 6,700 patients (363 deaths, 177 hospitals); 919 patients (12.1%) with missing APACHE IV acute physiology scores were excluded from the adjusted model. When adjusting for age, sex, APACHE IV acute physiology score, and ICU length of stay, the upper end repeated in direction and, for the 142-145 band, at a similar distance from unity (OR 1.37; 95% CI 1.06 to 1.77). Sodium below 136 mmol/L did not, and the symmetry of the curve did not reproduce. The 136-137 band lay below the reference (0.89, 0.60 to 1.33).


## Incremental value beyond the covariates

Adding a pre-discharge sodium term to the model including only the 11 measured covariates improved apparent discrimination for 30-day post-discharge mortality, and the spline improved discrimination more than the band (Table 4 and Figure 6). The covariates alone reached 0.754. The band moved the C-statistic to 0.764, a ΔC of 0.010 (95% CI 0.004 to 0.015; DeLong P = 0.001). The spline reached 0.771, a ΔC of 0.017 (0.009 to 0.024; P < 0.001). Sodium band without the covariates gave a C-statistic of 0.593. Every apparent DeLong interval for ΔC lay above zero. Ten-fold cross-validated calibration slopes were 0.948 for the covariates-only model, 0.948 for the band model, and 0.955 for the spline model; calibration intercepts were -0.001 for all three models, Brier scores were 0.04322, 0.04294, and 0.04258, and cross-validated ΔC was 0.009 for the band and 0.017 for the spline (Supplementary Table S6).


## Sodium, urea nitrogen, and dehydration

Discharge blood urea nitrogen was available for 16,664 patients, of whom 779 died. Adding it to the eleven covariates moved the 142 to 145 mmol/L estimate from 1.45 (1.18 to 1.80) to 1.41 (1.14 to 1.74), and the below 136 mmol/L estimate from 1.77 (1.45 to 2.17) to 1.80 (1.47 to 2.20). The above 145 mmol/L estimate fell from 3.31 (2.48 to 4.41) to 2.92 (2.18 to 3.91), so part of the hypernatraemic signal tracks retained solute.

Urea nitrogen carried an odds ratio of 1.16 per 10 mg/dL (1.11 to 1.21), and the ratio to creatinine 1.30 per 10 units (1.23 to 1.37). Substituting the ratio for urea nitrogen left the 142 to 145 mmol/L estimate at 1.41 (1.14 to 1.74). Stratifying at a ratio of 20 gave 1.44 (1.01 to 2.05) in 8,736 patients below the cut and 1.43 (1.09 to 1.87) in 7,928 above it, and the interaction with the band was not significant (P = 0.14 for urea nitrogen and P = 0.43 for the ratio). Above 145 mmol/L the estimate was 4.69 (2.85 to 7.73) below the cut and 2.57 (1.81 to 3.67) above it. Inside the 8,463 patients whose urea nitrogen stayed below 20 mg/dL, the 142 to 145 mmol/L estimate was 1.78 (1.25 to 2.54).


## Incremental value in eICU-CRD

In eICU-CRD, the direction and apparent increment were similar (Table 5). Of 6,700 patients with complete covariates, 363 died, and the cohort spanned 177 hospitals. The four covariates alone reached a C-statistic of 0.731. The band moved it to 0.744, a ΔC of 0.013 (95% CI 0.003 to 0.022; DeLong P = 0.008), and the spline gave 0.744, a ΔC of 0.013 (0.004 to 0.023; P = 0.006). Both DeLong intervals lay above zero. Because these intervals treat patients as independent, a 500-resample hospital-cluster bootstrap was also run; the 95% CI was 0.005 to 0.025 for the band and 0.006 to 0.025 for the spline, and all 500 resamples were valid (Supplementary Table S7).


## Stratified analysis by admission serum sodium

Of the 16,694 complete-case patients, admission sodium was available for 16,210 (768 deaths); 484 lacked an admission value. Stratification by admission sodium left the upper-end signal intact in every stratum (Table 6). Among patients admitted at 137 mmol/L or less (6,257 patients, 328 deaths), both ends carried excess odds, with OR 2.25 (1.67 to 3.02) for <136 and 3.08 (1.54 to 6.17) for >145. Among those admitted at 138 to 142 mmol/L (7,455 patients, 287 deaths), only the >145 band remained significant (3.55, 2.25 to 5.59), and the same held at admission of 143 mmol/L or more (2,498 patients, 153 deaths), where the >145 band gave 3.02 (1.84 to 4.95). The band-by-stratum interaction was not significant (likelihood-ratio P = 0.29), so the discharge association does not depend on the admission value.


## Acquisition origin of hypernatraemia

Restricting to admission sodium of 138 mmol/L or more (11,139 patients) and applying the acquisition definitions of Thongprayoon and colleagues [22], 756 patients stayed within 138 to 142 mmol/L throughout (15 deaths), 2,783 had community-acquired hypernatraemia (175 deaths), and 3,935 had hospital-acquired hypernatraemia (202 deaths). The 3,665 patients who dipped below 138 mmol/L without reaching 143 entered none of the three groups. Against the normal group, adjusted odds of 30-day death were 2.56 (1.45 to 4.50) for community-acquired and 2.22 (1.26 to 3.89) for hospital-acquired hypernatraemia (Table 7); the two acquisition groups did not differ from each other (OR 0.87, 0.69 to 1.09, P = 0.21). The normal reference held only 15 deaths, so these contrasts are exploratory.


## Correction by hospital day 3

All 2,783 community-acquired patients had a sodium value by hospital day 3. Persistent hypernatraemia (1,295 patients, 119 deaths) carried higher adjusted odds of 30-day death than optimal correction (1,096 patients, 48 deaths), with an OR of 1.81 (1.23 to 2.67). Over-correction (392 patients, 8 deaths) did not differ from optimal correction (0.66, 0.30 to 1.43). Failure to normalise sodium by day 3 therefore marks a higher-risk discharge group, while the over-corrected contrast rests on eight deaths and stays exploratory.


# Discussion

In this cohort of 18,467 sepsis survivors, the last serum sodium before discharge was associated with death in the following 30 days at both ends of its distribution, with a U-shaped curve and a nadir at 139.4 mmol/L. The upper-band estimate survived adjustment for 11 measured covariates, with a crude-to-adjusted shift of 19%. A post hoc split placed the excess at 144 to 145 mmol/L, a division that remains exploratory. Sodium added a small apparent increment in discrimination in MIMIC-IV, with a similar direction in eICU-CRD; the increment was internally cross-validated but not externally validated. These estimates describe associations between a measured concentration and outcome and carry no causal claim.

The direction agrees with Alpar and colleagues, who reported an OR of 4.06 (1.67 to 10.19) for dysnatraemia at presentation in 793 patients [7]. Their single emergency department cohort had 30-day mortality of 23.0% and included deaths before discharge; this cohort was restricted to ICU survivors with 4.6% mortality. Their 135 to 145 mmol/L reference absorbed 142 to 145 mmol/L, so the band gradient could not appear.

Our study extends the observations of Boland and colleagues, who studied discharge sodium after intracerebral haemorrhage. Sodium above 145 mmol/L within 24 hours gave an OR of 1.87 (1.40 to 2.48) against 145 mmol/L or less in 5,100 survivors [13]. The same band here gave 3.30 (2.47 to 4.40). Their comparator ran from hyponatraemia to mild hypernatraemia, sepsis entered their model as one covariate, and the sodium load of sepsis has no counterpart in haemorrhage.

Li and colleagues modelled sodium continuously in 34,925 MIMIC-IV patients and found risk rising about 4% per mmol/L above 140 [8]. Both analyses draw on the same database, but counting deaths from admission dilutes a per-mmol increment by patients who die before any discharge value exists, and a continuous slope averages across the band gradient reported here.

Thongprayoon and colleagues studied discharge sodium in 55,901 patients followed for one year against 138 to 142 mmol/L. The authors found a hazard ratio of 3.86 (3.05 to 4.88) at the top [16]. Re-estimated under their comparator, 143 to 145 mmol/L gave an OR of 1.62 (1.29 to 2.04), and above 145 mmol/L gave 2.99 (2.25 to 3.97). Both studies place the onset of risk inside the range that guidelines call normal.

Hypernatraemia defined at 142 mmol/L, or a stay at 143 to 147 mmol/L, carried ORs of 1.66 to 3.17 for in-hospital death [9,10,23]. A hazard ratio of 1.76 (1.56 to 1.98) applied to one-year mortality after discharge in cohorts not restricted to sepsis [22]. The finding that risk begins below the conventional threshold is established, and this study does not claim it.

In smaller and sicker cohorts, ICU-acquired hypernatraemia was a marker in 157 septic shock patients [24] and was associated with 28-day mortality in 179 elderly sepsis patients [25]. Twelve Australian ICUs described its prevalence, trajectory, and risk factors [26]. The 144 to 145 mmol/L estimate rests on 83 deaths, against 7 in the corresponding band of the largest cohort [16].

Patients in the upper bands were older, more often treated in a medical ICU, and less often discharged home than those in the lower bands. Table 1 shows absolute standardised differences and Supplementary Table S2 shows signed values, including ICU length of stay; the band estimate is conditional on these differences.

The increase in mortality was more prominent in hypernatraemia than in hyponatraemia, and several explanations may account for the upper-band signal. Hypernatraemia interferes with left ventricular function, insulin sensitivity, and neuromuscular stability [16]. Discharge disposition was withheld from the primary model because it was recorded with the exposure and may lie on the path to death; adding it in a sensitivity model moved the 142-145 estimate from 1.45 to 1.38 (Supplementary Table S5). A sodium in the upper normal range at discharge may mark incomplete correction of a positive fluid and sodium balance during resuscitation, or may reflect diuretics for volume overload or corticosteroid exposure.

Sodium fluctuation has also been associated with death in surgical ICU patients [27], general hospital admissions [28], and intracerebral haemorrhage [29], so a single pre-discharge value averages two courses rather than one concentration. The present study did not measure the rate of correction and cannot support a recommendation about it.

Quantitative balance work points the same way, since ICU-acquired hypernatraemia tracked with sodium intake exceeding excretion [30]. Medication and fluid balance data are absent, and discharge urea nitrogen was associated with the outcome without moving the band estimate, so the association is a marker rather than a causal signal.

The above 145 mmol/L band deserves a separate reading. The band held 607 of 18,467 admissions (3.3%) and 80 deaths (13.2%), the steepest step on the curve at an adjusted OR of 3.30 (2.47 to 4.40), and eICU-CRD gave 2.16 (1.63 to 2.86) in the same band. The discharge cohorts read this tail as incomplete correction rather than as a cause of death. Boland and colleagues attributed a persistent discharge elevation to earlier hyperosmolar therapy and to poor oral intake with a free water deficit [13]. Thongprayoon and colleagues linked persistent hypernatraemia to limited fluid intake in frail patients and to an untreatable underlying cause [16], and in a later cohort tied hospital-acquired hypernatraemia to sodium-containing fluids with diuretics and to failure to normalise sodium by hospital day 3 [22].

The same routes are plausible in sepsis survivors: resuscitation sodium still on board, thirst and access to water impaired by weakness and cognition, and older age blunting renal water conservation. Eighty deaths limit the precision of the band. The urea-to-creatinine check below places part of the tail alongside retained solute, so a discharge sodium above 145 mmol/L reads best alongside renal function, as a marker of correction not finished rather than a treatment target.

Read as a discharge marker, the finding is modest. Sodium is measured in almost every admission, costs little, and is already on the discharge summary before the patient leaves. Whether acting on it changes outcome is untested, and the gain in discrimination is small, so the claim stops at a small association with prognosis. The band held 3,108 of 18,467 admissions (16.8%), which sets the size of the group a prospective study would need to screen.

The nested models put a number on the added information, and the number is small: a ΔC of 0.010 for the band and 0.017 for the spline in MIMIC-IV, and 0.013 in eICU-CRD. The practical reading is narrow. Sodium tells a clinician that a survivor belongs to a higher-risk group, and it does so before the patient leaves and at no extra cost. Sodium does not reorder a discharge list by itself, and nothing here supports a sodium target. External validation of the increment, and a study of whether a model that carries it changes discharge review, remain to be done.

Two checks widened the base of that reading. Urea nitrogen, and then the ratio to creatinine, left the 142 to 145 mmol/L estimate at 1.41, and the band carried close to the same estimate above and below a ratio of 20, which argues against blood volume depletion as the whole explanation. The above 145 mmol/L band moved from 3.31 to 2.92 and was weaker in the high-ratio stratum, so the hypernatraemic tail does share variance with retained solute. In eICU-CRD, the direction and apparent increment were similar, with a ΔC of 0.013 in a cohort that used different sepsis criteria, a different outcome window, and four covariates; this is direction consistency, not external validation.

Our study has some limitations. First, this is a retrospective observational study. MIMIC-IV is single-centre, and the eICU-CRD analysis changes the sepsis definition, landmark, outcome, and adjustment set, so it tests the direction of the upper curve rather than validates the size of the estimate. Diuretics, fluid balance, steroid exposure, and the cause of dysnatraemia were not extracted, so residual confounding remains possible. Both databases are from the United States, which may limit generalizability. Second, the exposure is a single pre-discharge sodium value measured for clinical reasons, and patients without such a value were excluded. Extreme allocation of the 7,640 patients without a pre-discharge sodium value gave adjusted estimates from 1.38 to 1.44, but selection bias cannot be excluded. Hospice discharges (1,279) were excluded, and retaining them was not evaluated in a sensitivity analysis. Third, deaths recorded on the discharge date were excluded from the primary outcome; reclassifying 38 such records moved the 142-145 estimate to 1.48 (1.18 to 1.85). Fourth, complete-case analysis excluded 1,773 patients (9.60%); multiple imputation and other sensitivity analyses gave similar estimates. Fifth, discharge disposition may lie on the pathway from sodium to death and was omitted from the primary model; adding it gave a 142-145 estimate of 1.38. Hospital length of stay is also a post-exposure variable. Sixth, calibration and 10-fold cross-validation were internal, and apparent ΔC overestimates external performance. The eICU-CRD DeLong interval ignores hospital clustering, so a hospital-cluster bootstrap was used; the eICU analysis still provides direction consistency rather than external validation. We did not assess post-discharge sodium trajectories with mortality, and the cause of death was not investigated. Lastly, deaths after discharge were ascertained through linked registry records and readmissions through administrative records within the same hospital system, so under-recording unrelated to sodium is possible.

The present study has several strengths. The cohort is large and the exposure window is fixed at the 24 hours before discharge, with in-hospital deaths and hospice discharges excluded and one admission per patient. A spline describes the shape of the association. The upper-end direction was consistent in eICU-CRD, a second database with different sepsis criteria, outcome window, and covariates; the MIMIC-IV discrimination increment was small and internally cross-validated, and it was not externally validated. The reference band was data-derived, and the alternative reference frames are reported as sensitivity analyses.


# Conclusions

Among adults who survived a septic ICU admission, pre-discharge serum sodium of 138 to 141 mmol/L was associated with the lowest 30-day post-discharge mortality in this cohort, although the reference band was data-derived. Sodium outside this range, particularly above 145 mmol/L, was associated with higher mortality. Sodium added small prognostic information beyond the 11 measured covariates in MIMIC-IV, with direction consistency in eICU-CRD; the discrimination increment was small, internally cross-validated, and not externally validated. Further investigation is needed to determine whether sodium-informed discharge review improves patient outcomes.


# List of abbreviations

APACHE, Acute Physiology and Chronic Health Evaluation; CI, confidence interval; ΔC, difference in C-statistic; eICU-CRD, eICU Collaborative Research Database; ICD, International Classification of Diseases; ICU, intensive care unit; IQR, interquartile range; MIMIC-IV, Medical Information Mart for Intensive Care IV; OR, odds ratio; RECORD, REporting of studies Conducted using Observational Routinely-collected health Data; RRT, renal replacement therapy; SMD, standardised difference; SOFA, Sequential Organ Failure Assessment; STROBE, Strengthening the Reporting of Observational Studies in Epidemiology.


# Declarations


## Ethics approval and consent to participate

This study was conducted in accordance with the Declaration of Helsinki. Both databases were de-identified and distributed through PhysioNet under a credentialed data use agreement. The MIMIC-IV database was approved by the Institutional Review Boards of the Beth Israel Deaconess Medical Center and the Massachusetts Institute of Technology, with a waiver of informed consent. The eICU-CRD is a publicly available, de-identified database. No additional institutional ethics review or approval was required for this secondary analysis of de-identified data. Both sources were de-identified at extraction; no re-identification was attempted, and the files were held on an encrypted drive accessible only to the author.


## Consent for publication

Not applicable.


## Availability of data and materials

The datasets analyzed during the current study are available in the PhysioNet repository (MIMIC-IV version 3.1: https://physionet.org/content/mimiciv/3.1/; eICU-CRD version 2.0: https://physionet.org/content/eicu-crd/2.0/). Access requires completion of the required training and a signed data use agreement. The analysis code is available in Additional file 3 (package B86.13) and at https://github.com/outuhehe/pre-discharge-sodium-sepsis-mimic. Package B86.12 is archived at https://doi.org/10.5281/zenodo.25475432, and the concept record is at https://doi.org/10.5281/zenodo.24993186; B86.13 adds the hospital-cluster bootstrap sensitivity and the calibration tables and has not yet been deposited as a separate archived version.


## Competing interests

The author declares that they have no competing interests.


## Funding

None.


## Authors' contributions

QY: Conceptualization, Methodology, Software, Formal analysis, Investigation, Data curation, Writing – original draft, Writing – review and editing, Visualization. The author read and approved the final manuscript.


## Acknowledgements

Not applicable.


## Authors' information

Not applicable.


## Use of generative AI

During the preparation of this work, the author used ChatGPT (OpenAI) and Qwen2.5-Coder for language editing and coding assistance. After using these tools, the author reviewed and edited the content as needed and takes full responsibility for the content of the publication.


# References

1. Lei S, Ruan H, Zhao H, Feng Z, Wang J, Zhao G, et al. Long-term prognosis of sepsis survivors after hospital discharge: a systematic review and meta-analysis of observational studies. J Infect Public Health. 2026;19(5):103211. doi:10.1016/j.jiph.2026.103211

2. Lorencio-Cárdenas C, Vela E, Esteban-Torné E, Reina C, Horta-Puig AM, Ferret-Sánchez R, et al. Long-term mortality in sepsis survivors: a population-based study during 15 years. Crit Care Med. 2026. doi:10.1097/CCM.0000000000007415

3. Funk GC, Lindner G, Druml W, Metnitz B, Schwarz C, Bauer P, et al. Incidence and prognosis of dysnatremias present on ICU admission. Intensive Care Med. 2010;36(2):304-311. doi:10.1007/s00134-009-1692-0

4. Raman V, Ramanan M, Edwards F, Laupland KB. A contemporary narrative review of sodium homeostasis mechanisms, dysnatraemia, and the clinical relevance in adult critical illness. J Clin Med. 2025;14(19):6914. doi:10.3390/jcm14196914

5. Ng PY, Cheung RYT, Ip A, Chan WM, Sin WC, Yap DY. A retrospective cohort study on the clinical outcomes of patients admitted to intensive care units with dysnatremia. Sci Rep. 2023;13(1):21236. doi:10.1038/s41598-023-48399-5

6. Arzhan S, Roumelioti ME, Litvinovich I, Bologa CG, Unruh ML. Outcomes of hospital-acquired hypernatremia. Clin J Am Soc Nephrol. 2023;18(11):1396-1407. doi:10.2215/CJN.0000000000000250

7. Alpar S, Tatlıparmak AC. U-shaped relationship between sodium levels and short-term mortality in sepsis. Am J Emerg Med. 2025;97:227-232. doi:10.1016/j.ajem.2025.08.003

8. Li W, Li S, Yuan J, Chen X, Chen Q, Xiao C, et al. Association between serum sodium and 28-day mortality in sepsis patients: a secondary data analysis from three large critical illness cohorts. Ther Apher Dial. 2024;28(1):96-102. doi:10.1111/1744-9987.14066

9. Tsipotis E, Price LL, Jaber BL, Madias NE. Hospital-associated hypernatremia spectrum and clinical outcomes in an unselected cohort. Am J Med. 2018;131(1):72-82.e1. doi:10.1016/j.amjmed.2017.08.011

10. Thongprayoon C, Cheungpasitporn W, Yap JQ, Qian Q. Increased mortality risk associated with serum sodium variations and borderline hypo- and hypernatremia in hospitalized adults. Nephrol Dial Transplant. 2020;35(10):1746-1752. doi:10.1093/ndt/gfz098

11. Aiyagari V, Deibert E, Diringer MN. Hypernatremia in the neurologic intensive care unit: how high is too high? J Crit Care. 2006;21(2):163-172. doi:10.1016/j.jcrc.2005.10.002

12. Purtle SW, Moromizato T, McKane CK, Gibbons FK, Christopher KB. The association of red cell distribution width at hospital discharge and out-of-hospital mortality following critical illness. Crit Care Med. 2014;42(4):918-929. doi:10.1097/CCM.0000000000000118

13. Boland T, Henderson GV, Gibbons FK, Brouwers HB, Greenberg SM, Raffeld M, et al. Hypernatremia at hospital discharge and out of hospital mortality following primary intracerebral hemorrhage. Neurocrit Care. 2016;25(1):110-116. doi:10.1007/s12028-015-0234-6

14. Pehkonen LM, Collin S, Korhonen P, Nuotio MS. In-hospital hypernatremia prior to discharge to primary care hospitals predicts 90-day mortality in older hip fracture patients. Injury. 2025;56(3):112199. doi:10.1016/j.injury.2025.112199

15. Fernando MB, Ferreira I, Lourenço P. Admission and discharge sodium: chloride ratio in acute heart failure: the importance of electrolytes. Int J Cardiol. 2024;417:132528. doi:10.1016/j.ijcard.2024.132528

16. Thongprayoon C, Cheungpasitporn W, Petnak T, Ghamrawi R, Thirunavukkarasu S, Chewcharat A, et al. The prognostic importance of serum sodium levels at hospital discharge and one-year mortality among hospitalized patients. Int J Clin Pract. 2020;74(10):e13581. doi:10.1111/ijcp.13581

17. Johnson AEW, Bulgarelli L, Shen L, Gayles A, Shammout A, Horng S, et al. MIMIC-IV, a freely accessible electronic health record dataset. Sci Data. 2023;10(1):1. doi:10.1038/s41597-022-01899-x

18. Pollard TJ, Johnson AEW, Raffa JD, Celi LA, Mark RG, Badawi O. The eICU Collaborative Research Database, a freely available multi-center database for critical care research. Sci Data. 2018;5:180178. doi:10.1038/sdata.2018.178

19. Johnson AEW, Aboab J, Raffa JD, Pollard TJ, Deliberato RO, Celi LA, et al. A comparative analysis of sepsis identification methods in an electronic database. Crit Care Med. 2018;46(4):494-499. doi:10.1097/CCM.0000000000002965

20. DeLong ER, DeLong DM, Clarke-Pearson DL. Comparing the areas under two or more correlated receiver operating characteristic curves: a nonparametric approach. Biometrics. 1988;44(3):837-845. doi:10.2307/2531595

21. Benchimol EI, Smeeth L, Guttmann A, Harron K, Moher D, Petersen I, et al. The REporting of studies Conducted using Observational Routinely-collected health Data (RECORD) statement. PLoS Med. 2015;12(10):e1001885. doi:10.1371/journal.pmed.1001885

22. Thongprayoon C, Cheungpasitporn W, Petnak T, Miao J, Qian Q. Increased short-term and long-term mortality in community- and hospital-acquired hypernatraemia and in patients with delayed serum sodium correction. Int J Clin Pract. 2021;75(10):e14590. doi:10.1111/ijcp.14590

23. Chewcharat A, Thongprayoon C, Cheungpasitporn W, Mao MA, Thirunavukkarasu S, Kashani KB. Trajectories of serum sodium on in-hospital and 1-year survival among hospitalized patients. Clin J Am Soc Nephrol. 2020;15(5):600-607. doi:10.2215/CJN.12281019

24. Shi MQ, Chen J, Ji FH, Zhou H, Peng K, Wang J, et al. Prognostic impact of hypernatremia for septic shock patients in the intensive care unit. World J Clin Cases. 2025;13(7):95430. doi:10.12998/wjcc.v13.i7.95430

25. Liu X, Hong Y, Li B, Xu Y, Wang N, Liu H, et al. Hypernatremia is associated with mortality in severe elderly sepsis patients. PLoS One. 2024;19(11):e0310245. doi:10.1371/journal.pone.0310245

26. Nasser A, Chaba A, Laupland KB, Ramanan M, Tabah A, Attokaran AG, et al. ICU-acquired hypernatremia: prevalence, patient characteristics, trajectory, risk factors, and outcomes. Crit Care Resusc. 2024;26(4):303-310. doi:10.1016/j.ccrj.2024.09.003

27. Sakr Y, Rother S, Ferreira AM, Ewald C, Dünisch P, Riedemmann N, et al. Fluctuations in serum sodium level are associated with an increased risk of death in surgical ICU patients. Crit Care Med. 2013;41(1):133-142. doi:10.1097/CCM.0b013e318265f576

28. Liang S, Sun L, Zhang Y, Zhang Q, Jiang N, Zhu H, et al. Sodium fluctuation as a parameter in predicting mortality in general hospitalized patients. Front Med (Lausanne). 2024;11:1399638. doi:10.3389/fmed.2024.1399638

29. Sun S, Fei X, Gong K, Huang X. Dynamic sodium dysregulation predicts mortality in intracerebral hemorrhage: a retrospective cohort study of temporal variability and absolute thresholds. Neurosurg Rev. 2025;48(1):615. doi:10.1007/s10143-025-03781-x

30. Mestrom EHJ, van der Stam JA, Te Pas ME, van der Hoeven JG, van Riel NAW, Bindels AJGH, et al. Increased sodium intake and decreased sodium excretion in ICU-acquired hypernatremia: a prospective cohort study. J Crit Care. 2021;63:68-75. doi:10.1016/j.jcrc.2021.02.002


# Figure legends

Figure 1. Selection of the analytic cohorts. (A) MIMIC-IV: adults with a first sepsis hospitalisation who survived to discharge with a pre-discharge sodium value, 18,467 patients and 847 deaths; complete discharge creatinine and haemoglobin gave 16,694 patients and 782 deaths for adjusted analyses. (B) eICU-CRD: adults with a first ICU stay and sepsis, a sodium value in the last 24 hours before ICU discharge, and survival to ICU discharge, 7,619 patients, 405 deaths, and 192 hospitals; complete covariates gave 6,700 patients, 363 deaths, and 177 hospitals. ICU, intensive care unit.

Figure 2. Unadjusted Kaplan-Meier survival curves for the 30 days after hospital discharge, by pre-discharge sodium band. Death was the event, survivors were censored at 30 days, the log-rank P value is in the panel, and numbers at risk are below it.

Figure 3. Adjusted odds ratio for 30-day post-discharge mortality by pre-discharge serum sodium, from a restricted cubic spline with four knots referenced at 140 mmol/L. Shaded band, 138 to 141 mmol/L reference; dotted outline, 142 to 145 mmol/L; dotted vertical lines, cut-points at 136, 138, 141, and 145 mmol/L. Bars show the full cohort per 1 mmol/L bin, scaled to the peak of 2,125 patients at 138 mmol/L. Axis 125 to 155 mmol/L. OR, odds ratio.

Figure 4. Sensitivity analyses for the 142 to 145 mmol/L estimate. All rows use 138 to 141 mmol/L as the reference except the row re-cutting the exposed range at 143 to 145 mmol/L, which uses 138 to 142 mmol/L as the reference. Solid line, unity; dashed line, the primary estimate of 1.45.

Figure 5. Adjusted odds ratio for 142 to 145 mmol/L in six subgroups, each referenced to 138 to 141 mmol/L. Dashed line, overall estimate in Table 2. OR, odds ratio.

Figure 6. Incremental value of pre-discharge sodium beyond the eleven adjusted covariates (complete-case cohort, 16,694 patients, 782 deaths). Receiver operating characteristic curves for the covariates-only model and for the covariates plus the five-level sodium band.


# Tables

Table 1 Baseline characteristics by pre-discharge sodium band (mmol/L; n = 18,467)


| Variable | <136 | 136-137 | 138-141 | 142-145 | >145 | Total | P | SMD |
|---|---|---|---|---|---|---|---|---|
| Patients, n | 3,839 | 3,339 | 7,574 | 3,108 | 607 | 18,467 |  |  |
| Age, years | 64 (54-74) | 65 (54-75) | 66 (55-76) | 69 (57-80) | 73 (62-83) | 66 (55-77) | <0.001 | 0.14 |
| Male, n (%) | 2,393 (62.3) | 2,066 (61.9) | 4,396 (58.0) | 1,633 (52.5) | 339 (55.8) | 10,827 (58.6) | <0.001 | 0.11 |
| Charlson index | 5 (3-7) | 5 (3-7) | 5 (3-7) | 5 (3-7) | 6 (4-8) | 5 (3-7) | <0.001 | 0.13 |
| SOFA score, maximum | 3 (2-5) | 3 (2-4) | 3 (2-4) | 3 (2-4) | 3 (2-4) | 3 (2-4) | <0.001 | 0.02 |
| Invasive ventilation, n (%) | 2,070 (53.9) | 1,877 (56.2) | 4,019 (53.1) | 1,554 (50.0) | 326 (53.7) | 9,846 (53.3) | <0.001 | 0.06 |
| Non-invasive ventilation, n (%) | 138 (3.6) | 111 (3.3) | 300 (4.0) | 134 (4.3) | 42 (6.9) | 725 (3.9) | 0.001 | 0.02 |
| Renal replacement therapy, n (%) | 471 (12.3) | 250 (7.5) | 457 (6.0) | 145 (4.7) | 36 (5.9) | 1,359 (7.4) | <0.001 | 0.06 |
| Care unit, medical, n (%) | 960 (25.0) | 729 (21.8) | 1,924 (25.4) | 972 (31.3) | 219 (36.1) | 4,804 (26.0) | <0.001 | 0.13 |
| Care unit, medical-surgical, n (%) | 544 (14.2) | 500 (15.0) | 1,343 (17.7) | 631 (20.3) | 105 (17.3) | 3,123 (16.9) |  | 0.07 |
| Care unit, surgical, n (%) | 804 (20.9) | 663 (19.9) | 1,474 (19.5) | 678 (21.8) | 142 (23.4) | 3,761 (20.4) |  | 0.06 |
| Care unit, cardiovascular or coronary, n (%) | 1,431 (37.3) | 1,352 (40.5) | 2,558 (33.8) | 659 (21.2) | 110 (18.1) | 6,110 (33.1) |  | 0.28 |
| Care unit, neurological, n (%) | 81 (2.1) | 81 (2.4) | 249 (3.3) | 159 (5.1) | 28 (4.6) | 598 (3.2) |  | 0.09 |
| Care unit, other, n (%) | 19 (0.5) | 14 (0.4) | 26 (0.3) | 9 (0.3) | 3 (0.5) | 71 (0.4) |  | 0.01 |
| Hospital days | 10.0 (6.1-17.9) | 8.5 (5.4-14.9) | 8.0 (5.1-14.1) | 8.0 (5.0-14.9) | 9.0 (5.3-18.0) | 8.6 (5.3-15.2) | <0.001 | 0.01 |
| ICU days | 2.9 (1.5-5.7) | 2.5 (1.4-5.2) | 2.5 (1.4-5.1) | 2.9 (1.5-6.0) | 3.8 (1.9-9.0) | 2.7 (1.4-5.4) | <0.001 | 0.12 |
| Discharged home or with home health, n (%) | 1,866 (48.6) | 1,760 (52.7) | 3,951 (52.2) | 1,309 (42.1) | 149 (24.5) | 9,035 (48.9) | <0.001 | 0.20 |
| Discharge creatinine, mg/dL | 0.9 (0.7-1.5) | 0.9 (0.7-1.3) | 0.9 (0.7-1.3) | 0.9 (0.7-1.3) | 1.0 (0.7-1.5) | 0.9 (0.7-1.3) | <0.001 | 0.03 |
| Discharge haemoglobin, g/dL | 9.4 (8.4-10.6) | 9.6 (8.6-10.8) | 9.8 (8.7-11.1) | 9.7 (8.6-11.1) | 9.5 (8.4-11.0) | 9.6 (8.6-10.9) | <0.001 | 0.02 |
| Discharge sodium, mmol/L | 134 (132-135) | 137 (136-137) | 139 (138-140) | 143 (142-144) | 147 (146-148) | 138 (136-141) | <0.001 |  |
| 30-day post-discharge death, n (%) | 217 (5.65) | 120 (3.59) | 250 (3.30) | 180 (5.79) | 80 (13.18) | 847 (4.59) | <0.001 |  |


Values are median (interquartile range) or n (%), with column percentages. P values are from Kruskal-Wallis or chi-square tests and are descriptive and uncorrected for multiplicity. SMD is the absolute standardised difference between 142 to 145 and 138 to 141 mmol/L, with values above 0.10 taken as imbalance; signed standardised differences for the 142-145 versus 138-141 comparison and missingness by band are in Supplementary Table S2. Bands use the last serum sodium in the 24 hours before discharge, with 138 to 141 mmol/L as the reference. SOFA, Sequential Organ Failure Assessment; ICU, intensive care unit; RRT, renal replacement therapy; SMD, standardised difference.

Table 2 Pre-discharge serum sodium and 30-day post-discharge mortality, reference 138-141 mmol/L


| Sodium band (mmol/L) | n | Deaths, n (%) | Crude OR (95% CI) | Adjusted OR (95% CI) |
|---|---|---|---|---|
| <136 | 3,839 | 217 (5.65) | 1.76 (1.46-2.11) | 1.78 (1.46-2.17) |
| 136-137 | 3,339 | 120 (3.59) | 1.09 (0.88-1.36) | 1.20 (0.95-1.51) |
| 138-141 (reference) | 7,574 | 250 (3.30) | 1.00 | 1.00 |
| 142-145 | 3,108 | 180 (5.79) | 1.80 (1.48-2.19) | 1.45 (1.17-1.79) |
| >145 | 607 | 80 (13.18) | 4.45 (3.41-5.81) | 3.30 (2.47-4.40) |
| Post hoc split of 142-145 |  |  |  |  |
| 142-143 | 2,049 | 97 (4.73) | not tabulated | 1.18 (0.91-1.53) |
| 144-145 | 1,059 | 83 (7.84) | not tabulated | 1.96 (1.48-2.58) |


Four sodium bands are shown against 138 to 141 mmol/L, the data-derived reference band; the two rows below the rule are a post hoc split of 142 to 145 mmol/L. The post hoc rows can differ in the last digit from model-based odds ratios, and crude odds ratios are not tabulated for the split. The primary adjusted model includes the 11 covariates of Table 1 without discharge disposition and was fitted on 782 events across 20 parameters; the split model uses 21 parameters. OR, odds ratio; CI, confidence interval.

Table 3 Pre-discharge sodium and death after ICU discharge in eICU-CRD (7,619 patients, 405 deaths, 192 hospitals; adjusted model: 6,700 patients, 363 deaths, 177 hospitals)


| Band (mmol/L) | n | Deaths | Mortality (%) | Adjusted OR (95% CI) |
|---|---|---|---|---|
| Reference 138-141 (primary frame) |  |  |  |  |
| <136 | 1,585 | 68 | 4.29 | 1.12 (0.83-1.51) |
| 136-137 | 1,124 | 38 | 3.38 | 0.89 (0.60-1.33) |
| 138-141 | 2,670 | 114 | 4.27 | 1.00 (reference) |
| 142-145 | 1,509 | 91 | 6.03 | 1.37 (1.06-1.77) |
| >145 | 731 | 94 | 12.86 | 2.16 (1.63-2.86) |
| Reference 139-141 (alternative frame) |  |  |  |  |
| <136 | 1,585 | 68 | 4.29 | 1.17 (0.84-1.63) |
| 136-138 | 1,802 | 67 | 3.72 | 1.03 (0.75-1.40) |
| 139-141 | 1,992 | 85 | 4.27 | 1.00 (reference) |
| 142-145 | 1,509 | 91 | 6.03 | 1.43 (1.10-1.87) |
| >145 | 731 | 94 | 12.86 | 2.25 (1.68-3.01) |


The adjusted model is adjusted for age, sex, APACHE IV acute physiology score, and ICU length of stay, with errors clustered by hospital. Adjusted estimates use the 6,700 patients with complete covariates and 363 deaths; crude rates and band counts use all 7,619 patients and 405 deaths. Exposure is the last sodium in the 24 hours before ICU discharge, and the outcome is death in hospital within 28 days. The 139 to 141 block is a continuity check with a different reference.

Table 4 Incremental value of pre-discharge sodium beyond the eleven adjusted covariates (complete-case cohort, 16,694 patients and 782 deaths)


| Model | C-statistic | ΔC (95% CI) |
|---|---|---|
| Covariates only | 0.754 | Reference |
| Covariates plus sodium band | 0.764 | +0.010 (0.004 to 0.015) P = 0.001 |
| Covariates plus sodium spline | 0.771 | +0.017 (0.009 to 0.024) P < 0.001 |


ΔC is the difference in C-statistic against the covariates-only model, with DeLong intervals. The spline used four knots referenced at 140 mmol/L. A linear sodium term gave a ΔC of 0.000 (-0.001 to 0.001) and is not tabulated. Reference marks the covariates-only model. Ten-fold cross-validated calibration and Brier scores are in Supplementary Table S6.

Table 5 Incremental value of pre-discharge sodium in eICU-CRD (6,700 patients with complete covariates and 363 deaths in 177 hospitals)


| Model | C-statistic | ΔC (95% CI) |
|---|---|---|
| Covariates only | 0.731 | Reference |
| Covariates plus sodium band | 0.744 | +0.013 (0.003 to 0.022) P = 0.008 |
| Covariates plus sodium spline | 0.744 | +0.013 (0.004 to 0.023) P = 0.006 |


The four covariates are age, sex, APACHE IV acute physiology score, and ICU length of stay. ΔC follows Table 4, with DeLong intervals. Reference marks the covariates-only model. DeLong intervals treat patients as independent; a 500-resample hospital-cluster bootstrap gave a 95% CI of 0.005 to 0.025 for the band and 0.006 to 0.025 for the spline (Supplementary Table S7).

Table 6 Pre-discharge sodium and 30-day post-discharge death stratified by admission serum sodium (reference 138-141 mmol/L)


| Admission sodium stratum (mmol/L) | Band (mmol/L) | n | Deaths | Adjusted OR (95% CI) |
|---|---|---|---|---|
| ≤137 | <136 | 1,981 | 141 | 2.25 (1.67 to 3.02) |
| ≤137 | 136-137 | 1,334 | 63 | 1.41 (0.99 to 2.00) |
| ≤137 | 142-145 | 610 | 39 | 1.84 (1.22 to 2.77) |
| ≤137 | >145 | 102 | 11 | 3.08 (1.54 to 6.17) |
| 138-142 | <136 | 1,128 | 44 | 1.29 (0.89 to 1.87) |
| 138-142 | 136-137 | 1,295 | 40 | 1.17 (0.80 to 1.71) |
| 138-142 | 142-145 | 1,394 | 65 | 1.19 (0.87 to 1.65) |
| 138-142 | >145 | 215 | 29 | 3.55 (2.25 to 5.59) |
| ≥143 | <136 | 225 | 14 | 1.74 (0.90 to 3.35) |
| ≥143 | 136-137 | 277 | 9 | 0.83 (0.39 to 1.75) |
| ≥143 | 142-145 | 744 | 53 | 1.52 (0.99 to 2.33) |
| ≥143 | >145 | 231 | 35 | 3.02 (1.84 to 4.95) |


Each stratum adjusted for the 11 covariates. The band-by-stratum interaction gave a likelihood-ratio P of 0.29 on 8 degrees of freedom. Reference-band rows are omitted from the body; the three stratum totals are 6,257, 7,455, and 2,498 patients (328, 287, and 153 deaths), and admission sodium was available for 16,210 of 16,694 complete-case patients.

Table 7 Acquisition origin of hypernatraemia and 30-day post-discharge death (admission sodium 138 mmol/L or more; reference = normal throughout)


| Acquisition origin | n | Deaths | Adjusted OR (95% CI) |
|---|---|---|---|
| Normal throughout | 756 | 15 | 1.00 (reference) |
| Community-acquired | 2,783 | 175 | 2.56 (1.45 to 4.50) |
| Hospital-acquired | 3,935 | 202 | 2.22 (1.26 to 3.89) |


Adjusted for the 11 covariates in 6,761 complete cases with 359 deaths; the n and deaths columns describe the full 7,474 patients and 392 deaths in the acquisition subgroup. Hospital-acquired versus community-acquired hypernatraemia gave an OR of 0.87 (0.69 to 1.09). The normal reference held 15 deaths, so the contrasts are exploratory.


# Additional files

Additional file 1. Format: PDF (.pdf). Title: Supplementary methods, tables and figures. Description: Supplementary Methods, Tables S1 to S7, and Figures S1 and S2.

Additional file 2. Format: PDF (.pdf). Title: STROBE checklist. Description: Completed STROBE checklist for this cohort study.

Additional file 3. Format: ZIP (.zip). Title: Analysis code. Description: Package B86.13: R and SQL scripts that build the cohort and produce every estimate, table, and figure, with the run order, the checks the chain performs, and the expected numbers. No patient data are included; MIMIC-IV v3.1 and eICU-CRD v2.0 remain under the PhysioNet data use agreement.

Additional file 4. Format: PDF (.pdf). Title: RECORD checklist. Description: Completed RECORD checklist for this cohort study, with the location of each item in the manuscript.
