# 65_fig5_forest.R -- Figure 5, sensitivity forest for the 142-145 mmol/L
# band against the 138-141 reference, 30-day mortality.
#
# The twelve display rows live in docs/FIG5_SENSITIVITY_ROWS.csv, one row per
# estimate, with the model, n, deaths, odds ratio and 95% confidence limits.
# The row values are transcribed at the precision printed in the manuscript
# from the sensitivity outputs of stages 63, 66 and 72 to 86; the script draws
# them and does not refit any model.
#
# Outputs: figs/fig5_sensitivity_forest.png and .pdf

PROJ <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(PROJ)) stop("set MIMIC_PROJ to the project root first")
setwd(PROJ)

rows <- read.csv(file.path("docs", "FIG5_SENSITIVITY_ROWS.csv"),
                 stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(nrow(rows) == 12L)
stopifnot(all(c("label", "n", "deaths", "or", "lo", "hi") %in% names(rows)))
stopifnot(all(is.finite(rows$n)), all(is.finite(rows$deaths)))
stopifnot(all(is.finite(rows$lo)), all(is.finite(rows$hi)))
stopifnot(all(rows$lo > 0), all(rows$hi >= rows$lo))
if (any(!is.na(rows$or) & (rows$or < rows$lo | rows$or > rows$hi))) {
  stop("a point estimate lies outside its confidence interval")
}

y <- rev(seq_len(nrow(rows)) - 1)
hdr <- max(y) + 0.85

draw <- function() {
  par(mar = c(5.0, 18.0, 1.0, 25.0), plt = c(0.30, 0.58, 0.22, 0.94),
      mgp = c(2.4, 0.5, 0), tcl = -0.25, xpd = NA)
  plot(NA, xlim = c(0.72, 2.62), ylim = c(-0.75, max(y) + 0.75),
       log = "x", axes = FALSE, xlab = "", ylab = "")
  segments(1.0, -0.55, 1.0, max(y) + 0.62, col = "black", lwd = 0.9)
  segments(1.45, -0.55, 1.45, max(y) + 0.62, col = "black", lwd = 0.7, lty = 2)
  segments(rows$lo, y, rows$hi, y, col = "black", lwd = 1.1)
  segments(rows$lo, y - 0.13, rows$lo, y + 0.13, col = "black", lwd = 1.0)
  segments(rows$hi, y - 0.13, rows$hi, y + 0.13, col = "black", lwd = 1.0)
  for (i in seq_len(nrow(rows))) {
    if (is.na(rows$or[i])) {
      segments(rows$lo[i], y[i], rows$hi[i], y[i], col = "black", lwd = 4.0)
    } else {
      points(rows$or[i], y[i], pch = 15, cex = 0.72, col = "black")
    }
  }
  axis(1, at = c(0.8, 1.0, 1.2, 1.5, 2.0, 2.5),
       labels = c("0.8", "1.0", "1.2", "1.5", "2.0", "2.5"), cex.axis = 0.95)
  text(grconvertX(0.285, from = "ndc", to = "user"), y, rows$label,
       adj = c(1, 0.5), cex = 0.92, xpd = NA)
  mtext("Odds ratio for 30-day mortality, 142-145 vs reference stated in row (95% CI)",
        side = 1, line = 3.0, cex = 1)

  for (i in seq_len(nrow(rows))) {
    if (is.na(rows$or[i])) {
      txt <- sprintf("%.2f to %.2f", rows$lo[i], rows$hi[i])
    } else {
      txt <- sprintf("%.2f (%.2f-%.2f)", rows$or[i], rows$lo[i], rows$hi[i])
    }
    text(grconvertX(0.595, from = "ndc", to = "user"), y[i], txt,
         adj = c(0, 0.5), cex = 1, xpd = NA)
    text(grconvertX(0.845, from = "ndc", to = "user"), y[i],
         format(rows$n[i], big.mark = ",", trim = TRUE),
         adj = c(1, 0.5), cex = 1, xpd = NA)
    text(grconvertX(0.955, from = "ndc", to = "user"), y[i],
         format(rows$deaths[i], big.mark = ",", trim = TRUE),
         adj = c(1, 0.5), cex = 1, xpd = NA)
  }
  text(grconvertX(0.595, from = "ndc", to = "user"), hdr, "OR (95% CI)",
       adj = c(0, 0.5), cex = 1, xpd = NA)
  text(grconvertX(0.845, from = "ndc", to = "user"), hdr, "Records",
       adj = c(1, 0.5), cex = 1, xpd = NA)
  text(grconvertX(0.955, from = "ndc", to = "user"), hdr, "Deaths",
       adj = c(1, 0.5), cex = 1, xpd = NA)
}

png(file.path("figs", "fig5_sensitivity_forest.png"), width = 7.2, height = 3.4,
    units = "in", res = 300, pointsize = 7.2, type = "cairo")
draw()
dev.off()

pdf(file.path("figs", "fig5_sensitivity_forest.pdf"), width = 7.2, height = 3.4,
    pointsize = 7.2, useDingbats = FALSE)
draw()
dev.off()

cat(sprintf("figure 5: %d rows; %d with a point estimate, %d with an interval only\n",
            nrow(rows), sum(!is.na(rows$or)), sum(is.na(rows$or))))
cat("wrote figs/fig5_sensitivity_forest.png and .pdf\n")
