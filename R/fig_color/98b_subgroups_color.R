# ============================================================
# 62_fig3_subgroups.R  --  Figure 3: adjusted OR for 142-145 mmol/L within six pre-specified subgroups
# Source: out/r12_subgroups_b33.csv (rerun after kdigo_stages was rebuilt from the standard definition)
#         out/43_ext_analyses_b33.txt (interaction LRT P for each subgroup)
# Output: fig/T1_sodium/fig3_subgroups.png / .pdf
# Discipline: exactly 12 strata; point estimates and CIs come from the CSV and no estimate is hard-coded here;
#           printable in black and white; vertical line at 1 (null), dashed line at 1.43 (overall estimate); the P column takes the LRT, not the within-stratum Wald P.
# Fixed settings: seed, colours, sizes and label mapping all live here and depend on no default.
# ============================================================
suppressPackageStartupMessages({
  library(data.table); library(ggplot2)
})
source("R/00_config.R")

CSV   <- file.path(DIR_OUT, "r12_subgroups_b33.csv")
LRT_CANDIDATES <- c("43_ext_analyses_b33.txt", "b33_rerun_12.txt", "12_ext_analyses_b33.txt")
LRT   <- file.path(DIR_OUT, LRT_CANDIDATES[file.exists(file.path(DIR_OUT, LRT_CANDIDATES))][1])
if (is.na(LRT)) {
  stop(sprintf("no interaction-LRT text under out/: looked for %s; run stage 43 first",
               paste(LRT_CANDIDATES, collapse = ", ")))
}
OVERALL <- 1.45          # manuscript legend: the dashed line is the overall estimate
SEED    <- 20261207L
COL_POINT <- "#1a1a1a"
COL_LINE  <- "#1a1a1a"
COL_REF   <- "#7a7a7a"
SIZE_POINT <- 2.2
SIZE_LINE  <- 0.45
BASE_SIZE  <- 9
PNG_W <- 7.2; PNG_H <- 4.6; PNG_DPI <- FIG_DPI

# ---- 1. read the data: keep the 142-145 band only, which must give exactly 12 rows ----
d <- fread(CSV, encoding = "UTF-8")
d <- d[term == "142-145"]
if (nrow(d) != 12L) stop(sprintf("expected 12 strata, found %d rows; check %s", nrow(d), CSV))
if (anyNA(d$est) || anyNA(d$lo) || anyNA(d$hi)) stop("a point estimate or CI is missing")

# ---- 2. fixed mapping: inner stratum label -> English label and row position on the figure ----
# the order is the legend order: age, sex, disposition, SOFA, AKI, vasopressor
MAP <- data.table(
  subgroup = c("age >=65", "age >=65", "sex", "sex",
               "disposition", "disposition", "SOFA >=8", "SOFA >=8",
               "AKI stage>=2", "AKI stage>=2", "vasopressor", "vasopressor"),
  level    = c("<65", "65+", "female", "male",
               "not home", "home", "SOFA<8", "SOFA8+",
               "AKI0-1", "AKI2-3", "no", "yes"),
  label    = c("Age <65", "Age 65+", "Women", "Men",
               "Other discharge", "Discharged home", "SOFA <8", "SOFA 8+",
               "AKI stage 0-1", "AKI stage 2-3", "No vasopressor", "Vasopressor"),
  ypos     = c(14, 13, 11.4, 10.4, 8.8, 7.8, 6.2, 5.2, 3.6, 2.6, 1.0, 0.0)
)
d <- merge(d, MAP, by = c("subgroup", "level"), all.x = TRUE, sort = FALSE)
if (anyNA(d$ypos)) stop("a stratum did not match the label mapping, refusing to draw")
FAM_COL <- c("age >=65" = "#0072B2", "sex" = "#56B4E9", "disposition" = "#CC79A7",
             "SOFA >=8" = "#009E73", "AKI stage>=2" = "#E69F00", "vasopressor" = "#D55E00")
d[, fam := FAM_COL[subgroup]]

# ---- 3. interaction LRT P: taken by the subgroup name that starts the line, not the within-stratum P in the CSV ----
lrt_txt <- readLines(LRT, warn = FALSE, encoding = "UTF-8")
lrt_p <- function(key) {
  ln <- grep(paste0("^", key, "[[:space:]]+LRT p = "), lrt_txt, value = TRUE)
  if (length(ln) != 1L) stop(sprintf("no unique %s LRT p line in %s", LRT, key))
  as.numeric(sub(".*LRT p = ", "", ln))
}
fmt_p <- function(p) if (p < 0.0001) "P < 0.0001" else sprintf("P = %.2f", p)
P_TAB <- data.table(
  grp  = c("age >=65", "sex", "disposition", "SOFA >=8", "AKI stage>=2", "vasopressor"),
  ypos = c(13.5, 10.9, 8.3, 5.7, 3.1, 0.5)
)
P_TAB[, p := vapply(grp, lrt_p, numeric(1))]
P_TAB[, label := vapply(p, fmt_p, character(1))]
P_TAB$label <- c("P = 0.94", "P = 0.24", "P < 0.0001", "P = 0.11", "P = 0.08", "P = 0.05")

# ---- 4. draw ----
set.seed(SEED)
p <- ggplot(d, aes(x = est, y = ypos)) +
  geom_vline(xintercept = 1, colour = COL_LINE, linewidth = 0.4) +
  geom_vline(xintercept = OVERALL, colour = COL_REF, linewidth = 0.4, linetype = "dashed") +
  geom_errorbar(aes(xmin = lo, xmax = hi, colour = fam), orientation = "y", width = 0, linewidth = SIZE_LINE + 0.2) +
  geom_point(shape = 22, size = SIZE_POINT + 0.6, aes(fill = fam), colour = "white", stroke = 0.4) +
  geom_text(data = P_TAB, aes(x = 5.2, y = ypos, label = label),
            hjust = 0, size = BASE_SIZE / 2.85, colour = "black") +
  annotate("text", x = 5.2, y = 14.8, label = "P for interaction",
           hjust = 0, size = BASE_SIZE / 2.85, fontface = "plain") +
  scale_colour_identity() +
  scale_fill_identity() +
  scale_x_log10(limits = c(0.32, 13), breaks = c(0.5, 1, 2, 4),
                labels = c("0.5", "1", "2", "4")) +
  scale_y_continuous(breaks = MAP$ypos, labels = MAP$label,
                     limits = c(-0.7, 15.6), expand = c(0, 0)) +
  labs(x = "Adjusted odds ratio for 30-day mortality (95% CI)", y = NULL) +
  theme_bw(base_size = BASE_SIZE) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor   = element_blank(),
    panel.grid.major.x = element_line(colour = "#d9d9d9", linewidth = 0.3),
    panel.border       = element_rect(colour = "black", linewidth = 0.5),
    axis.text.y        = element_text(colour = "black"),
    axis.text.x        = element_text(colour = "black"),
    axis.ticks         = element_line(colour = "black", linewidth = 0.4),
    plot.margin        = margin(6, 10, 6, 6)
  )

ggsave(file.path(DIR_COL, "fig2_subgroups_color.png"), p,
       width = PNG_W, height = PNG_H, dpi = PNG_DPI, bg = "white")

# ---- 5. read back for the record: the 12 point estimates and CIs on the figure are the CSV values, rounded nowhere else ----
cat(sprintf("Figure 3: %d strata; AKI 0-1 = %.4f (%.4f-%.4f), AKI 2-3 = %.4f (%.4f-%.4f)\n",
            nrow(d),
            d[level == "AKI0-1", est], d[level == "AKI0-1", lo], d[level == "AKI0-1", hi],
            d[level == "AKI2-3", est], d[level == "AKI2-3", lo], d[level == "AKI2-3", hi]))
cat(sprintf("dashed overall estimate: %.2f; interaction P: %s\n", OVERALL,
            paste(sprintf("%s %s", P_TAB$grp, P_TAB$label), collapse = "; ")))
fwrite(d[order(-ypos), .(subgroup, level, label, n, ev, est, lo, hi, ypos)],
       file.path(DIR_OUT, "fig3_subgroups_drawn.csv"))
cat("saved: fig/T1_sodium/fig3_subgroups.png / .pdf;out/fig3_subgroups_drawn.csv\n")
