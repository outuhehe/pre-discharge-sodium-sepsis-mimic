# ============================================================
# 08_fig_flow.R  --  Figure 2: cohort selection flow diagram
# Source: out/26_dlab_flow.txt (written by sql/26_dlab_flow.sql); the pre-rename
# name out/dlab_16_flow.txt is still accepted, so an old out/ keeps working
# Every number in the figure is parsed from that file, never typed by hand; printable in black and white
# ============================================================
suppressPackageStartupMessages({ library(ggplot2); library(data.table) })
source("R/00_config.R")

# ---- parse the flow counts ----
FLOW_CANDIDATES <- c("26_dlab_flow.txt", "dlab_16_flow.txt")
flow_file <- FLOW_CANDIDATES[file.exists(file.path(DIR_OUT, FLOW_CANDIDATES))][1]
if (is.na(flow_file)) {
  stop(sprintf("no flow text under out/: looked for %s; run stage 26 first",
               paste(FLOW_CANDIDATES, collapse = ", ")))
}
lines <- readLines(file.path(DIR_OUT, flow_file), warn = FALSE)
lines <- lines[grepl("^ [1-5] ", lines)]
if (length(lines) != 5) stop(sprintf("parsed %d flow lines, expected 5; check the stage 26 output", length(lines)))
parts   <- strsplit(lines, "\\|")
n_hadm  <- as.integer(trimws(vapply(parts, `[`, "", 2)))
n_subj  <- as.integer(trimws(vapply(parts, `[`, "", 3)))
d30     <- as.integer(trimws(vapply(parts, `[`, "", 4)))

cat("flow counts parsed:\n")
print(data.table(step = 1:5, n_hadm, n_subj, d30))

# excluded at each step = difference between adjacent steps
excl <- n_hadm[-5] - n_hadm[-1]

fmt <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)

main <- data.table(
  y = 5:1,
  lab = c(
    sprintf("MIMIC-IV ICU admissions\n(one ICU stay per hospitalisation)\n%s (%s patients)",
            fmt(n_hadm[1]), fmt(n_subj[1])),
    sprintf("Sepsis by Sepsis-3 criteria\n%s (%s patients)", fmt(n_hadm[2]), fmt(n_subj[2])),
    sprintf("After excluding hospice discharge\n%s (%s patients)", fmt(n_hadm[3]), fmt(n_subj[3])),
    sprintf("With pre-discharge serum sodium\n%s (%s patients)", fmt(n_hadm[4]), fmt(n_subj[4])),
    sprintf("First sepsis hospitalisation per patient\nANALYTIC COHORT\n%s (%s deaths)",
            fmt(n_hadm[5]), fmt(d30[5]))
  )
)
excl_dt <- data.table(
  y = c(4.5, 3.5, 2.5, 1.5),
  lab = c(sprintf("Excluded, no sepsis\n%s", fmt(excl[1])),
          sprintf("Excluded, hospice\ndischarge %s", fmt(excl[2])),
          sprintf("Excluded, missing\ndischarge sodium %s", fmt(excl[3])),
          sprintf("Excluded, repeat\nhospitalisation %s", fmt(excl[4])))
)

x_main <- 3.2; x_excl <- 8.0

gp <- ggplot() +
  geom_rect(data = main, aes(xmin = x_main - 1.75, xmax = x_main + 1.75,
                             ymin = y - 0.33, ymax = y + 0.33),
            fill = "white", colour = "black", linewidth = 0.5) +
  geom_text(data = main, aes(x = x_main, y = y, label = lab), size = 3.1, lineheight = 1.0) +
  geom_rect(data = excl_dt, aes(xmin = x_excl - 1.15, xmax = x_excl + 1.15,
                                ymin = y - 0.24, ymax = y + 0.24),
            fill = "white", colour = "grey35", linewidth = 0.4) +
  geom_text(data = excl_dt, aes(x = x_excl, y = y, label = lab), size = 2.9,
            colour = "grey20", lineheight = 1.0) +
  annotate("segment", x = x_main, xend = x_main, y = c(4.67, 3.67, 2.67, 1.67),
           yend = c(4.33, 3.33, 2.33, 1.33), linewidth = 0.5,
           arrow = arrow(length = unit(0.10, "inches"), type = "closed")) +
  annotate("segment", x = x_main + 1.75, xend = x_excl - 1.15, y = c(4.5, 3.5, 2.5, 1.5),
           yend = c(4.5, 3.5, 2.5, 1.5), linetype = "dashed", linewidth = 0.35,
           colour = "grey35") +
  coord_cartesian(xlim = c(0.4, 9.6), ylim = c(0.35, 5.75), expand = FALSE) +
  theme_void(base_size = 11) +
  theme(plot.margin = margin(8, 8, 8, 8))

dir.create(DIR_T1_FIG, recursive = TRUE, showWarnings = FALSE)
ggsave(file.path(DIR_T1_FIG, "fig2_flow_cohort.png"), gp, width = 7.2, height = 5.2,
       dpi = FIG_DPI, bg = "white")
ggsave(file.path(DIR_T1_FIG, "fig2_flow_cohort.pdf"), gp, width = 7.2, height = 5.2,
       bg = "white")

# ---- assertions: the endpoint must match the cohort and the exclusions must add up ----
if (n_hadm[5] != N_EXPECT_FIRST) stop("flow endpoint does not match N_EXPECT_FIRST")
if (d30[5] != EV_EXPECT_FIRST)   stop("flow endpoint event count does not match EV_EXPECT_FIRST")
if (sum(excl) + n_hadm[5] != n_hadm[1]) stop("the exclusions do not close with the starting count")
cat(sprintf("[PASS] start %s = excluded %s + end %s (events %s)\n",
            fmt(n_hadm[1]), fmt(sum(excl)), fmt(n_hadm[5]), fmt(d30[5])))
cat("saved: fig/T1_sodium/fig2_flow_cohort.png / .pdf\n")
# Compose the submitted two-panel Figure 2: panel A is the MIMIC-IV flow above,
# panel B is the eICU-CRD flow shipped as figs/Figure2_B_eICU.png.
py <- Sys.which("python")
if (nzchar(py)) {
  status <- system2(py, file.path("py", "58_merge_fig2.py"))
  if (status != 0) warning("Figure 2 merge returned a non-zero status")
} else {
  warning("python not found; panel A was written but the merged Figure 2 was not rebuilt")
}
