# ============================================================
# 72_fig3_rerun.R -- redraw Figure 3: adjusted OR for 142-145 in six subgroups under the 138-141 reference and 11 covariates
# Source: rows 16-27 of out/rerun_all_B46.csv (the full rerun at R/68); the interaction P also comes from that run's console output
# Output: fig/T1_sodium/fig3_subgroups.png / .pdf (same names, overwritten), out/fig3_subgroups_drawn_B46.csv
# Discipline: exactly 12 strata; point estimates and CIs come from the CSV and no estimate is hard-coded here;
#           printable in black and white; vertical line at 1, dashed line at 1.45 (the new overall estimate)
# ============================================================
suppressPackageStartupMessages({library(data.table); library(ggplot2)})
source("R/00_config.R")

CSV <- file.path(DIR_OUT, "rerun_all_B46.csv")
raw <- fread(CSV)
main <- raw[item == "main 30d"]
if (nrow(main) != 1L) stop("the main 30d row is missing or duplicated")
OVERALL <- main$OR[1]
ints <- fread(file.path(DIR_OUT, "subgroup_interactions.csv"))
INT_P <- setNames(ints$p, ints$group)

COL_POINT <- "#1a1a1a"; COL_LINE <- "#1a1a1a"; COL_REF <- "#7a7a7a"
SIZE_POINT <- 2.2; SIZE_LINE <- 0.45; BASE_SIZE <- 9
PNG_W <- 7.2; PNG_H <- 4.6; PNG_DPI <- FIG_DPI

raw <- fread(CSV)
sg <- raw[grepl("^subgroup ", item)]
sg[, `:=`(grp = sub("^subgroup ([a-z0-9]+)=.*$", "\\1", item),
          lvl = sub("^.*=(TRUE|FALSE)$", "\\1", item))]
if (nrow(sg) != 12L) stop("the subgroup rows are not 12")

MAP <- data.table(
  grp = c("age65","age65","male","male","home","home","sofa8","sofa8","aki2","aki2","vaso","vaso"),
  lvl = c("FALSE","TRUE","FALSE","TRUE","FALSE","TRUE","FALSE","TRUE","FALSE","TRUE","FALSE","TRUE"),
  label = c("Age <65","Age 65+","Women","Men",
            "Other discharge","Discharged home","SOFA <8","SOFA 8+",
            "AKI stage 0-1","AKI stage 2-3","No vasopressor","Vasopressor"),
  ypos = c(14, 13, 11.4, 10.4, 8.8, 7.8, 6.2, 5.2, 3.6, 2.6, 1.0, 0.0),
  pgrp = c("age65","age65","male","male","home","home","sofa8","sofa8","aki2","aki2","vaso","vaso")
)
d <- merge(sg, MAP, by = c("grp","lvl"), all.x = TRUE, sort = FALSE)
if (anyNA(d$ypos)) stop("a stratum did not match the label mapping")

fmt_p <- function(p) if (p < 0.0001) "P < 0.0001" else sprintf("P = %.2f", p)
P_TAB <- data.table(pgrp = c("age65","male","home","sofa8","aki2","vaso"),
                    ypos = c(13.5, 10.9, 8.3, 5.7, 3.1, 0.5))
P_TAB[, p := INT_P[pgrp]][, label := vapply(p, fmt_p, character(1))]

p <- ggplot(d, aes(x = OR, y = ypos)) +
  geom_vline(xintercept = 1, colour = COL_LINE, linewidth = 0.4) +
  geom_vline(xintercept = OVERALL, colour = COL_REF, linewidth = 0.4, linetype = "dashed") +
  geom_errorbar(aes(xmin = lo, xmax = hi), orientation = "y", width = 0,
                colour = COL_LINE, linewidth = SIZE_LINE) +
  geom_point(shape = 22, size = SIZE_POINT, fill = "white", colour = COL_POINT, stroke = 0.6) +
  geom_text(data = P_TAB, aes(x = 5.6, y = ypos, label = label), hjust = 0,
            size = BASE_SIZE / 2.85) +
  annotate("text", x = 5.6, y = 14.8, label = "P for interaction", hjust = 0,
           size = BASE_SIZE / 2.85) +
  scale_x_log10(limits = c(0.32, 10), breaks = c(0.5, 1, 2, 4), labels = c("0.5", "1", "2", "4")) +
  scale_y_continuous(breaks = MAP$ypos, labels = MAP$label, limits = c(-0.7, 15.6), expand = c(0, 0)) +
  labs(x = "Adjusted odds ratio for 30-day mortality (95% CI)", y = NULL) +
  theme_bw(base_size = BASE_SIZE) +
  theme(panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(),
        panel.grid.major.x = element_line(colour = "#d9d9d9", linewidth = 0.3),
        panel.border = element_rect(colour = "black", linewidth = 0.5),
        axis.text.y = element_text(colour = "black"),
        axis.text.x = element_text(colour = "black"),
        axis.ticks = element_line(colour = "black", linewidth = 0.4),
        plot.margin = margin(6, 10, 6, 6))

ggsave(file.path(DIR_T1_FIG, "fig3_subgroups.png"), p, width = PNG_W, height = PNG_H,
       dpi = PNG_DPI, bg = "white")
ggsave(file.path(DIR_T1_FIG, "fig3_subgroups.pdf"), p, width = PNG_W, height = PNG_H, bg = "white")

fwrite(d[order(-ypos), .(label, n, events, OR, lo, hi, ypos)],
       file.path(DIR_OUT, "fig3_subgroups_drawn_B46.csv"))
cat("rows:", nrow(d), "\n")
print(d[order(-ypos), .(label, n, events, OR, lo, hi)])
cat("dashed:", OVERALL, "| P:", paste(P_TAB$pgrp, P_TAB$label, collapse = "; "), "\n")
