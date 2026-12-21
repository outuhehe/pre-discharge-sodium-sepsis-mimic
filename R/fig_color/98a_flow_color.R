# ============================================================
# 58_alt_fig_flow_v6.R -- Figure 2 (v7): add the complete-case exit after the six steps of v6 (B29)
# Source: out/31_dlab_flow.txt (written by sql/31_dlab_flow.sql, 7 steps); the pre-rename name
#         out/dlab_21_flow.txt is still accepted
# v7 change: step 6 "complete covariates" is counted in SQL; the numbers in the figure are still parsed from that file only
# ============================================================
suppressPackageStartupMessages({ library(ggplot2); library(data.table) })
source("R/00_config.R")

FLOW_CANDIDATES <- c("31_dlab_flow.txt", "dlab_21_flow.txt")
flow_file <- FLOW_CANDIDATES[file.exists(file.path(DIR_OUT, FLOW_CANDIDATES))][1]
if (is.na(flow_file)) {
  stop(sprintf("no seven-step flow text under out/: looked for %s; run stage 31 first",
               paste(FLOW_CANDIDATES, collapse = ", ")))
}
raw_lines <- readLines(file.path(DIR_OUT, flow_file), warn = FALSE)
lines <- raw_lines[grepl("^ [0-6] ", raw_lines)]
if (length(lines) == 7L) {
  parts  <- strsplit(lines, "\\|")
} else {
  dlines <- trimws(raw_lines[grepl("^[[:space:]]+[0-6][[:space:]]", raw_lines)])
  dlines <- dlines[grepl("\\|", dlines)]
  if (length(dlines) != 7L) stop(sprintf("parsed %d flow lines, expected 7", length(dlines)))
  parts <- strsplit(dlines, "[[:space:]]*\\|[[:space:]]*")
}
if (length(parts) != 7L) stop(sprintf("parsed %d flow lines, expected 7", length(parts)))
n_hadm <- as.integer(trimws(vapply(parts, `[`, "", 2)))
n_subj <- as.integer(trimws(vapply(parts, `[`, "", 3)))
d30    <- as.integer(trimws(vapply(parts, `[`, "", 4)))

cat("flow counts parsed:\n"); print(data.table(step = 0:6, n_hadm, n_subj, d30))

excl <- n_hadm[-7] - n_hadm[-1]   # six exclusions: death / no sepsis / hospice / no sodium / repeat admission / missing covariates
fmt  <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)

pct_cc <- 100 * (n_hadm[6] - n_hadm[7]) / n_hadm[6]

main <- data.table(
  y = 7:1,
  lab = c(
    sprintf("MIMIC-IV ICU admissions, adults\n(one ICU stay per hospitalisation)\n%s (%s patients)",
            fmt(n_hadm[1]), fmt(n_subj[1])),
    sprintf("Survived to hospital discharge\n%s (%s patients)",
            fmt(n_hadm[2]), fmt(n_subj[2])),
    sprintf("Sepsis by Sepsis-3 criteria\n%s (%s patients)",
            fmt(n_hadm[3]), fmt(n_subj[3])),
    sprintf("After excluding hospice discharge\n%s (%s patients)",
            fmt(n_hadm[4]), fmt(n_subj[4])),
    sprintf("With pre-discharge serum sodium\n%s (%s patients)",
            fmt(n_hadm[5]), fmt(n_subj[5])),
    sprintf("First sepsis hospitalisation per patient\nANALYTIC COHORT\n%s (%s deaths)",
            fmt(n_hadm[6]), fmt(d30[6])),
    sprintf("Complete covariates (creatinine and\nhaemoglobin recorded)\nANALYSIS SAMPLE\n%s (%s deaths)",
            fmt(n_hadm[7]), fmt(d30[7]))
  )
)
excl_dt <- data.table(
  y = c(6.5, 5.5, 4.5, 3.5, 2.5, 1.5),
  lab = c(sprintf("Excluded, death or no\nusable discharge time %s", fmt(excl[1])),
          sprintf("Excluded, no sepsis\n%s", fmt(excl[2])),
          sprintf("Excluded, hospice\ndischarge %s", fmt(excl[3])),
          sprintf("Excluded, missing\ndischarge sodium %s", fmt(excl[4])),
          sprintf("Excluded, repeat\nhospitalisation %s", fmt(excl[5])),
          sprintf("Excluded, missing creatinine\nor haemoglobin %s (%.2f%%)",
                  fmt(excl[6]), pct_cc))
)

x_main <- 3.2; x_excl <- 8.0

gp <- ggplot() +
  geom_rect(data = main, aes(xmin = x_main - 1.75, xmax = x_main + 1.75,
                             ymin = y - 0.33, ymax = y + 0.33),
            fill = c(rep("#E8F1F8", 5), "#E6F4EF", "#FFF4E0"), colour = c(rep("#0072B2", 5), "#009E73", "#E69F00"), linewidth = 0.6) +
  geom_text(data = main, aes(x = x_main, y = y, label = lab), size = 3.1, lineheight = 1.0) +
  geom_rect(data = excl_dt, aes(xmin = x_excl - 1.15, xmax = x_excl + 1.15,
                                ymin = y - 0.24, ymax = y + 0.24),
            fill = "#FBE9E7", colour = "#D55E00", linewidth = 0.4) +
  geom_text(data = excl_dt, aes(x = x_excl, y = y, label = lab), size = 2.9,
            colour = "#8C3B2E", lineheight = 1.0) +
  annotate("segment", x = x_main, xend = x_main, y = c(6.67, 5.67, 4.67, 3.67, 2.67, 1.67),
           yend = c(6.33, 5.33, 4.33, 3.33, 2.33, 1.33), linewidth = 0.5,
           arrow = arrow(length = unit(0.10, "inches"), type = "closed"), colour = "#0072B2") +
  annotate("segment", x = x_main + 1.75, xend = x_excl - 1.15, y = c(6.5, 5.5, 4.5, 3.5, 2.5, 1.5),
           yend = c(6.5, 5.5, 4.5, 3.5, 2.5, 1.5), linetype = "dashed", linewidth = 0.35,
           colour = "#D55E00") +
  coord_cartesian(xlim = c(0.4, 9.6), ylim = c(0.35, 7.75), expand = FALSE) +
  theme_void(base_size = 11) +
  theme(plot.margin = margin(8, 8, 8, 8))

png(file.path(DIR_COL, "fig1_flow_color.png"), width = 2160, height = 2160,
    res = FIG_DPI, bg = "white")
print(gp)
dev.off()

if (n_hadm[6] != N_EXPECT_FIRST) stop("main cohort does not match N_EXPECT_FIRST")
if (d30[6]   != EV_EXPECT_FIRST) stop("main cohort event count does not match EV_EXPECT_FIRST")
if (n_hadm[7] != N_CC_EXPECT)    stop("complete-case count does not match N_CC_EXPECT")
if (d30[7]   != EV_CC_EXPECT)    stop("complete-case event count does not match EV_CC_EXPECT")
if (sum(excl) + n_hadm[7] != n_hadm[1]) stop("the exclusions do not close with the starting count")
cat(sprintf("[PASS] start %s = excluded %s + analysis sample %s (events %s); complete-case loss %.2f%%\n",
            fmt(n_hadm[1]), fmt(sum(excl)), fmt(n_hadm[7]), fmt(d30[7]), pct_cc))
cat("saved: fig/T1_sodium/fig2_flow_cohort.png / .pdf\n")
