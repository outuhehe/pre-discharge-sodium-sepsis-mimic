# Figure numbering map (v22, current manuscript)

Current main-figure number -> source file -> producing script:
Fig 1 (flow, A MIMIC + B eICU) -> color/fig1_flow_combined_color.png -> R/fig_color/98a_flow_color.R + 98d_flowB_color.R + py/fig_color_merge_flow.py
Fig 2 (Kaplan-Meier, descending survival) -> color/fig3_km_color.png -> R/fig_color/98c_km_color.R
Fig 3 (RCS spline) -> color/fig6_rcs_color.png -> R/fig_color/98e_rcs_color.R + py/make_rcs_color.py
Fig 4 (sensitivity forest) -> out/fig4_sensitivity_v5.png -> R/97_v5_figs.R
Fig 5 (subgroups) -> color/fig2_subgroups_color.png -> R/fig_color/98b_subgroups_color.R
Fig 6 (ROC / incremental) -> out/fig5_roc_v5.png -> R/97_v5_figs.R (and R/94_fig6.R)

Supplementary figures S1, S2 unchanged (figs_supp/).
Palette: Okabe-Ito (<136 #0072B2, 136-137 #56B4E9, 138-141 #009E73, 142-145 #E69F00, >145 #D55E00).
KM is plotted as descending survival probability (0-100%), matching the manuscript.

New analyses (manuscript v14+ additions) are produced by R/99_imitate.R:
means (admission/discharge), head-to-head >145 vs <136, admission-sodium strata + interaction,
acquisition origin (community/hospital-acquired), correction by hospital day 3.
Outputs: out/99_imitate.txt and out/99_*.csv (single source of those numbers).
Incremental value / BUN / eICU increment: R/91,92,93,94,95,95b,96.
