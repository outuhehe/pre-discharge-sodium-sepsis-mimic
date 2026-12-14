# Recolored copy of 57_fig_rcs.R (spline + histogram), writing into color/.
import os, sys

SRC = os.path.join(os.environ["MIMIC_PROJ"], "R", "57_fig_rcs.R")
DST = os.path.join(os.environ["MIMIC_PROJ"], "R", "fig_color", "98e_rcs_color.R")
OUT = os.path.join(os.environ["MIMIC_PROJ"], "color")
os.makedirs(OUT, exist_ok=True)
if not os.path.exists(SRC):
    print("note: legacy R/57_fig_rcs.R not shipped; R/fig_color/98e_rcs_color.R already in package, skipping regeneration")
    sys.exit(0)

t = open(SRC, encoding="utf-8").read()
reps = [
    ("library(data.table); library(rms); library(ggplot2); library(cowplot)",
     "library(data.table); library(rms); library(ggplot2)"),
    ('fill = "grey84", colour = "white", linewidth = 0.12, alpha = 0.70,',
     'fill = "#56B4E9", colour = "white", linewidth = 0.12, alpha = 0.55,'),
    ('geom_ribbon(aes(ymin = lower, ymax = upper), fill = "grey78", alpha = 0.45)',
     'geom_ribbon(aes(ymin = lower, ymax = upper), fill = "#0072B2", alpha = 0.18)'),
    ('geom_line(linewidth = 0.9, colour = "black")',
     'geom_line(linewidth = 1.1, colour = "#0072B2")'),
    ('geom_vline(xintercept = cuts, linetype = "dotted", linewidth = 0.35, colour = "grey45")',
     'geom_vline(xintercept = cuts, linetype = "dotted", linewidth = 0.45, colour = "#D55E00")'),
    ('fill = "grey88", alpha = 0.40)',
     'fill = "#009E73", alpha = 0.15)'),
    ('fill = NA, colour = "grey25", linetype = "dotted", linewidth = 0.4)',
     'fill = NA, colour = "#E69F00", linetype = "dotted", linewidth = 0.5)'),
    ('size = 2.4, colour = "grey30", vjust = 1)',
     'size = 2.4, colour = "#D55E00", vjust = 1)'),
    ('colour = "grey20", vjust = 0)',
     'colour = "#0072B2", vjust = 0)'),
    ('ggsave(file.path(DIR_T1_FIG, "fig1_rcs_na.png"), p, width = 6.6, height = 5.2,',
     'ggsave(file.path(DIR_COL, "fig6_rcs_color.png"), p, width = 6.6, height = 5.2,'),
    ('ggsave(file.path(DIR_T1_FIG, "fig1_rcs_na.pdf"), p, width = 6.6, height = 5.2,\n       bg = "white")\n', ''),
    ('fwrite(pd, file.path(DIR_OUT, "fig1_rcs_curve.csv"))',
     'fwrite(pd, file.path(DIR_COL, "fig6_rcs_curve.csv"))'),
]
for o, n in reps:
    if o not in t:
        print("MISS", o[:50])
        sys.exit(1)
    t = t.replace(o, n, 1)
    print("ok", o[:50])
open(DST, "w", encoding="utf-8").write(t)
print("copy written")