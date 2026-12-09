# 64_fig4_cif.R -- Figure 4, cumulative incidence of 30-day readmission by
# discharge sodium band, with death as a competing event.
#
# Inputs (written earlier in the chain):
#   out/t1_readm.csv  readmission and death flags with days (SQL stage 29)
#   out/na_hosp.csv   discharge sodium and days to death (SQL stage 10)
#
# Outputs:
#   figs/fig4_cif_readmission.png and .pdf
#   out/fig4_cif_curves.csv  the plotted grid, for audit
#
# The cumulative incidence is computed here in base R, with no package beyond
# those shipped with R. The grid and the event handling match the assembly
# script that produced the submitted image: events are processed at 0.25-day
# steps, readmission counts first, death removes subjects from the risk set.

PROJ <- Sys.getenv("MIMIC_PROJ", unset = "")
if (!nzchar(PROJ)) stop("set MIMIC_PROJ to the project root first")
setwd(PROJ)

rd <- read.csv(file.path("out", "t1_readm.csv"), stringsAsFactors = FALSE)
nh <- read.csv(file.path("out", "na_hosp.csv"), stringsAsFactors = FALSE)

stopifnot(all(c("hadm_id", "readm30", "readm_days", "death30") %in% names(rd)))
stopifnot(all(c("hadm_id", "na_dc", "band", "days_to_death") %in% names(nh)))
stopifnot(!anyNA(nh$na_dc))

# Manuscript primary bands: cut at 138, not at 139. The SQL panel carries the
# earlier 136-138/139-141 split, so recode from the raw discharge sodium here.
nh$band <- ifelse(nh$na_dc < 136, "<136",
           ifelse(nh$na_dc <= 137, "136-137",
           ifelse(nh$na_dc <= 141, "138-141",
           ifelse(nh$na_dc <= 145, "142-145", ">145"))))
nb <- table(factor(nh$band, levels = c("<136", "136-137", "138-141", "142-145", ">145")))
stopifnot(nb["136-137"] == 3339L, nb["138-141"] == 7574L)

band_of <- setNames(nh$band, as.character(nh$hadm_id))
dtd <- setNames(nh$days_to_death, as.character(nh$hadm_id))

# one row per admission: time and event (1 readmission, 2 death, 0 censored)
ev <- matrix(NA_real_, nrow = nrow(rd), ncol = 2)
for (i in seq_len(nrow(rd))) {
  id <- as.character(rd$hadm_id[i])
  tr <- NA_real_
  if (!is.na(rd$readm30[i]) && rd$readm30[i] == 1 && !is.na(rd$readm_days[i])) {
    tr <- as.numeric(rd$readm_days[i])
  }
  td <- NA_real_
  if (!is.na(rd$death30[i]) && rd$death30[i] == 1) {
    z <- dtd[id]
    if (length(z) == 1L && !is.na(z)) td <- as.numeric(z)
  }
  if (!is.na(tr) && (is.na(td) || tr <= td)) {
    ev[i, ] <- c(tr, 1)
  } else if (!is.na(td)) {
    ev[i, ] <- c(td, 2)
  } else {
    ev[i, ] <- c(30, 0)
  }
}

bands <- c("<136", "136-137", "138-141", "142-145", ">145")
groups <- setNames(vector("list", length(bands)), bands)
for (i in seq_len(nrow(rd))) {
  k <- band_of[as.character(rd$hadm_id[i])]
  if (is.na(k)) stop("admission without a sodium band: ", rd$hadm_id[i])
  groups[[k]] <- rbind(groups[[k]], ev[i, ])
}
if (any(vapply(groups, is.null, logical(1)))) {
  stop("empty sodium band: ", paste(bands[vapply(groups, is.null, logical(1))], collapse = ", "))
}

cif_curve <- function(data, horizon = 30, step = 0.25) {
  data <- data[order(data[, 1]), , drop = FALSE]
  n <- nrow(data)
  s <- 1
  cif <- 0
  i <- 1L
  g <- 0
  out <- matrix(NA_real_, nrow = 0, ncol = 2)
  while (g <= horizon + 1e-9) {
    while (i <= n && data[i, 1] <= g + 1e-9) {
      t <- data[i, 1]
      j <- i
      d1 <- 0
      d2 <- 0
      d0 <- 0
      while (j <= n && data[j, 1] == t) {
        if (data[j, 2] == 1) d1 <- d1 + 1
        if (data[j, 2] == 2) d2 <- d2 + 1
        if (data[j, 2] == 0) d0 <- d0 + 1
        j <- j + 1
      }
      if (n > 0) {
        cif <- cif + s * d1 / n
        s <- s * (1 - (d1 + d2) / n)
      }
      n <- n - (d1 + d2 + d0)
      i <- j
    }
    out <- rbind(out, c(g, cif * 100))
    g <- g + step
  }
  out
}

curves <- setNames(vector("list", length(bands)), bands)
for (k in bands) curves[[k]] <- cif_curve(groups[[k]])

grid <- curves[[bands[1]]][, 1]
tab <- data.frame(day = grid)
for (k in bands) tab[[k]] <- curves[[k]][, 2]
write.csv(tab, file.path("out", "fig4_cif_curves.csv"), row.names = FALSE)

labels <- c("<136", "136-137", "138-141 (reference)", "142-145", ">145")
ltys <- c(1, 2, 1, 3, 4)
lwds <- c(1, 1, 2, 1.4, 1)

draw <- function() {
  par(mar = c(3.9, 3.9, 0.5, 0.5), mgp = c(2.1, 0.5, 0), tcl = -0.25,
      las = 0, cex.axis = 0.95, xaxs = "i", yaxs = "i")
  plot(NA, xlim = c(0, 30), ylim = c(0, 28), axes = FALSE, xlab = "", ylab = "")
  for (i in seq_along(bands)) {
    lines(curves[[bands[i]]][, 1], curves[[bands[i]]][, 2],
          lty = ltys[i], lwd = lwds[i], col = "black")
  }
  axis(1, at = seq(0, 30, 5), cex.axis = 0.95)
  axis(2, at = seq(0, 25, 5), cex.axis = 0.95, las = 1)
  mtext("Days since hospital discharge", side = 1, line = 2.1, cex = 1, las = 0)
  mtext("Cumulative incidence of readmission (%)", side = 2, line = 2.2, cex = 1, las = 0)
  final <- vapply(bands, function(k) tail(curves[[k]][, 2], 1), numeric(1))
  legend("topleft",
         legend = sprintf("%s (%.1f%%)", labels, final),
         lty = ltys, lwd = lwds, col = "black", bty = "n",
         cex = 0.88, seg.len = 2.4, x.intersp = 0.8, y.intersp = 1.05,
         inset = c(0.01, 0.01))
}

png(file.path("figs", "fig4_cif_readmission.png"), width = 3.4, height = 2.9,
    units = "in", res = 300, pointsize = 7.5, type = "cairo")
draw()
dev.off()

pdf(file.path("figs", "fig4_cif_readmission.pdf"), width = 3.4, height = 2.9,
    pointsize = 7.5, useDingbats = FALSE)
draw()
dev.off()

final <- vapply(bands, function(k) tail(curves[[k]][, 2], 1), numeric(1))
cat(sprintf("figure 4: %d admissions in %d bands\n", sum(vapply(groups, nrow, integer(1))), length(bands)))
cat(sprintf("30-day cumulative incidence: %s\n",
            paste(sprintf("%s %.1f%%", bands, final), collapse = "; ")))
cat("wrote figs/fig4_cif_readmission.png and .pdf, out/fig4_cif_curves.csv\n")
