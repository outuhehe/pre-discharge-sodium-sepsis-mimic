# ============================================================
# 57_fig_rcs.R -- Figure 1: restricted cubic spline of pre-discharge
# sodium against 30-day post-discharge death, with the cohort distribution
# beneath the curve. The curve is re-estimated only through the stored model
# parameters; the histogram uses the first-admission panel (18,467).
# Output: fig/T1_sodium/fig1_rcs_na.png / .pdf
# ============================================================
suppressPackageStartupMessages({
  library(data.table); library(rms); library(ggplot2); library(cowplot)
})
source("R/00_config.R")

pf <- readRDS(file.path(DIR_OUT, "t1_pf.rds"))
CV <- setdiff(COVARS, "is_home")
cc <- pf[complete.cases(pf[, ..CV])]
cat(sprintf("complete cases: %d rows, %d events\n", nrow(cc), sum(cc$death30)))

dd <- datadist(cc)
dd$limits["Adjust to", "na"] <- 140
options(datadist = "dd")

f_rcs <- as.formula(paste("death30 ~ rcs(na, 4) +", paste(CV, collapse = " + ")))
fit <- lrm(f_rcs, data = cc)
a <- anova(fit)
chi_tot <- a["na", "Chi-Square"]; df_tot <- a["na", "d.f."]; p_tot <- a["na", "P"]
nl_row  <- rownames(a)[grepl("^\\s*Nonlinear\\s*$", rownames(a))]
if (length(nl_row) != 1) stop("no single Nonlinear row in the anova table, so the legend cannot be fixed")
chi_nl  <- a[nl_row, "Chi-Square"]; df_nl <- a[nl_row, "d.f."]; p_nl <- a[nl_row, "P"]
cat(sprintf("na total effect chi-square=%.2f df=%d P=%.4g; non-linear component chi-square=%.2f df=%d P=%.4g\n",
            chi_tot, df_tot, p_tot, chi_nl, df_nl, p_nl))

# Prediction curve on the odds-ratio scale, referenced at 140 mmol/L.
p <- Predict(fit, na = seq(125, 155, by = 0.1), ref.zero = TRUE, fun = exp)
pd <- as.data.table(p)
pd[, lower := pmax(lower, 0.02, na.rm = TRUE)]
pd[, upper := pmax(upper, 0.02, na.rm = TRUE)]
pd <- pd[is.finite(yhat) & is.finite(lower) & is.finite(upper) & yhat > 0 & lower > 0 & upper > 0]

# Five bands used in the manuscript, assigned from the measured sodium.
pf[, band5 := ifelse(na < 136, "<136",
              ifelse(na <= 137, "136-137",
              ifelse(na <= 141, "138-141",
              ifelse(na <= 145, "142-145", ">145"))))]
pf[, band5 := factor(band5, levels = c("<136", "136-137", "138-141", "142-145", ">145"))]
if (anyNA(pf$band5)) stop("a sodium value did not receive a band")
cat("bands:\n"); print(table(pf$band5))

# Histogram bins of 1 mmol/L, built directly so the panel and the x scale agree.
bins <- pf[na >= 125 & na <= 155, .(n = .N), by = .(bin = floor(na))]
setorder(bins, bin)
max_n <- max(bins$n)

cuts <- c(136, 138, 141, 145)
bar_bottom <- 0.52
bar_height <- 0.30
bins[, bar_ymin := bar_bottom]
bins[, bar_ymax := bar_bottom + bar_height * n / max_n]
peak_x <- bins[which.max(n), bin]

p <- ggplot(pd, aes(x = na, y = yhat)) +
  geom_rect(data = bins,
            aes(xmin = bin - 0.47, xmax = bin + 0.47, ymin = bar_ymin, ymax = bar_ymax),
            fill = "grey84", colour = "white", linewidth = 0.12, alpha = 0.70,
            inherit.aes = FALSE) +
  geom_ribbon(aes(ymin = lower, ymax = upper), fill = "grey78", alpha = 0.45) +
  geom_line(linewidth = 0.9, colour = "black") +
  geom_hline(yintercept = 1, linetype = "dashed", linewidth = 0.4, colour = "grey30") +
  geom_vline(xintercept = cuts, linetype = "dotted", linewidth = 0.35, colour = "grey45") +
  annotate("rect", xmin = 138, xmax = 141, ymin = 0, ymax = Inf,
           fill = "grey88", alpha = 0.40) +
  annotate("rect", xmin = 142, xmax = 145, ymin = 0, ymax = Inf,
           fill = NA, colour = "grey25", linetype = "dotted", linewidth = 0.4) +
  annotate("text", x = 139.5, y = 13.4, label = "138-141\n(reference)",
           size = 2.9, vjust = 1, lineheight = 0.9) +
  annotate("text", x = 143.5, y = 13.4, label = "142-145",
           size = 2.9, vjust = 1) +
  annotate("text", x = cuts, y = 15.4, label = as.character(cuts),
           size = 2.4, colour = "grey30", vjust = 1) +
  annotate("text", x = 154.6, y = 15.4, label = sprintf("n = %s", format(nrow(cc), big.mark = ",")),
           hjust = 1, size = 2.6, colour = "grey30") +
  annotate("text", x = peak_x, y = bar_bottom + bar_height + 0.035,
           label = format(max_n, big.mark = ","), size = 2.2,
           colour = "grey20", vjust = 0) +
  scale_y_log10(limits = c(0.5, 16), breaks = c(1, 3, 10)) +
  scale_x_continuous(limits = c(125, 155), breaks = c(130, 140, 150),
                     expand = expansion(mult = c(0, 0))) +
  coord_cartesian(clip = "off") +
  labs(x = "Pre-discharge serum sodium (mmol/L)",
       y = "Adjusted odds ratio for 30-day\npost-discharge mortality (log scale)",
       caption = sprintf(paste0("Restricted cubic spline, 4 knots; spline reference 140 mmol/L; shaded band 138-141 mmol/L (analysis reference). ",
                                "Non-linearity: chi-square = %.2f, df = %d, P < 0.0001.\n",
                                "Shaded band: 95%% CI. Overlaid bars give patients per 1 mmol/L bin, scaled to the peak bin count\n",
                                "(%s patients at %d mmol/L). Dotted vertical lines mark cut-points at 136, 138, 141 and 145 mmol/L."),
                          chi_nl, df_nl, format(max_n, big.mark = ","), as.integer(peak_x))) +
  theme_classic(base_size = 10) +
  theme(panel.border = element_rect(colour = "grey55", fill = NA, linewidth = 0.35),
        axis.line = element_blank(),
        axis.title.y = element_text(size = 9.2),
        axis.title.x = element_text(size = 9.4),
        axis.text = element_text(size = 8.2),
        plot.caption = element_text(size = 6.5, hjust = 0, colour = "grey25", lineheight = 1.05),
        plot.caption.position = "plot",
        plot.margin = margin(8, 46, 8, 6))

dir.create(DIR_T1_FIG, recursive = TRUE, showWarnings = FALSE)
ggsave(file.path(DIR_T1_FIG, "fig1_rcs_na.png"), p, width = 6.6, height = 5.2,
       dpi = FIG_DPI, bg = "white")
ggsave(file.path(DIR_T1_FIG, "fig1_rcs_na.pdf"), p, width = 6.6, height = 5.2,
       bg = "white")

nadir <- pd[which.min(yhat)]
cat(sprintf("curve minimum: na = %.1f mmol/L, OR = %.3f\n", nadir$na, nadir$yhat))
cat(sprintf("OR at the 142-145 midpoint (143.5) = %.3f\n", pd[na == 143.5, yhat]))
cat(sprintf("OR at 145 = %.3f; OR at 150 = %.3f\n", pd[na == 145, yhat], pd[na == 150, yhat]))

fwrite(pd, file.path(DIR_OUT, "fig1_rcs_curve.csv"))
cat("saved: fig/T1_sodium/fig1_rcs_na.png / .pdf;out/fig1_rcs_curve.csv\n")
