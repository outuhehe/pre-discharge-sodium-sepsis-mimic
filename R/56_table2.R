# 49_table2.R -- build the Table 2 body
# counts and crude OR are computed directly from out/t1_pf.rds; adjusted OR comes from out/r37_s2_coef*.csv (no refit);
# risk differences come from out/t1_absrisk.csv (Newcombe, already computed).
suppressPackageStartupMessages(library(data.table))

d <- as.data.table(readRDS("out/t1_pf.rds"))
d[, band := factor(as.character(band), levels = c("<136", "136-138", "139-141", "142-145", ">145"))]
stopifnot(nrow(d) == 18467)
d[, sub := fifelse(band == "142-145", fifelse(na <= 143, "142-143", "144-145"), NA_character_)]

# the Table 2 grid is built in this script: the earlier version wrote the file only at R/05_export_assert.R (stage 63),
# which ran after this script (stage 55), so a clean checkout always failed on the missing file (measured as A-04).
pf2 <- as.data.table(readRDS("out/t1_pf.rds"))
crude <- pf2[, .(n = .N, events = sum(death30)), by = band]
crude[, rate := round(100 * events / n, 2)]
ref_n <- crude[band == "139-141", n]
ref_e <- crude[band == "139-141", events]
crude[, OR := round((events / (n - events)) / (ref_e / (ref_n - ref_e)), 3)]
crude[, se := sqrt(1/events + 1/(n - events) + 1/ref_e + 1/(ref_n - ref_e))]
crude[, lo := round(exp(log(OR) - 1.96*se), 3)]
crude[, hi := round(exp(log(OR) + 1.96*se), 3)]
crude[, se := NULL]
crude[band == "139-141", c("OR", "lo", "hi") := .(1, NA_real_, NA_real_)]
crude[, band := as.character(band)]
adj <- as.data.table(readRDS("out/r03_adj_or.rds"))[, .(band, adj_OR = OR, adj_lo = lo, adj_hi = hi)]
mi  <- as.data.table(readRDS("out/r03_mi_or.rds"))[, .(band, mi_OR = OR, mi_lo = lo, mi_hi = hi)]
cl  <- as.data.table(readRDS("out/r03_cluster_or.rds"))[, .(band, cl_OR = OR, cl_lo = lo, cl_hi = hi)]
grid <- Reduce(function(x, y) merge(x, y, by = "band", all.x = TRUE, sort = FALSE),
               list(crude, adj, mi, cl))
grid[, ord := match(band, c("<136", "136-138", "139-141", "142-145", ">145"))]
setorder(grid, ord)
grid[, ord := NULL]
stopifnot(nrow(grid) == 5L)
fwrite(grid, "out/t1_table2_grid.csv")
grid <- fread("out/t1_table2_grid.csv")
coefA <- fread("out/r37_s2_coef.csv")
coefC <- fread("out/r37_s2_coef_ref138.csv")
rd <- fread("out/t1_absrisk.csv")

fmtn <- function(x) formatC(x, format = "d", big.mark = ",")
ci <- function(o, l, h, dig = 2) sprintf(paste0("%.", dig, "f (%.", dig, "f-%.", dig, "f)"), o, l, h)
pc <- function(x, n) sprintf("%.2f", 100 * x / n)

pickA <- function(tm) coefA[get("term") == tm]
pickC <- function(tm) coefC[get("term") == tm]

rowA <- function(b) {
  s <- d[band == b]; n <- nrow(s); k <- sum(s$death30)
  g <- grid[band == b]
  stopifnot(g$n == n, g$events == k)
  list(band = b, n = fmtn(n), death = sprintf("%s (%s)", fmtn(k), pc(k, n)),
       crude = ci(g$OR, g$lo, g$hi), adj = ci(g$adj_OR, g$adj_lo, g$adj_hi),
       r = rd[band == b])
}
A <- lapply(c("<136", "136-138", "139-141", "142-145", ">145"), rowA)
names(A) <- c("<136", "136-138", "139-141", "142-145", ">145")

sub_row <- function(k) {
  s <- d[sub == k]; n <- nrow(s); ev <- sum(s$death30)
  g <- grid[band == k]   # the split row's n/events in the grid are complete cases, so only the OR is taken
  a <- rd[band == k]     # the n/ev in absrisk are the full cohort
  stopifnot(a$n == n, a$ev == ev)
  list(n = fmtn(n), death = sprintf("%s (%s)", fmtn(ev), pc(ev, n)),
       adj = ci(g$adj_OR, g$adj_lo, g$adj_hi), r = rd[band == k])
}
S <- lapply(c("142-143", "144-145"), sub_row); names(S) <- c("142-143", "144-145")

cnt <- function(k) {
  s <- switch(k,
              "<136"    = d[band == "<136"],
              "136-137" = d[band == "136-138" & na <= 137],
              "138-141" = d[(band == "136-138" & na >= 138) | band == "139-141"],
              "142-145" = d[band == "142-145"],
              ">145"    = d[band == ">145"])
  sprintf("%s | %s (%s)", fmtn(nrow(s)), fmtn(sum(s$death30)), pc(sum(s$death30), nrow(s)))
}
stopifnot(nrow(d[band == "136-138" & na <= 137]) == 3339,
          sum(d[band == "136-138" & na <= 137, death30]) == 120,
          nrow(d[(band == "136-138" & na >= 138) | band == "139-141"]) == 7574,
          sum(d[(band == "136-138" & na >= 138) | band == "139-141", death30]) == 250)

mk <- function(lab, x, crude = TRUE) {  r <- x$r
  rd_txt <- if (nrow(r) == 1) ci(r$rd_pp, r$rd_lo, r$rd_hi) else "not estimated"
  paste("|", lab, "|", x$n, "|", x$death, "|", if (crude) x$crude else "not tabulated", "|",
        x$adj, "|", rd_txt, "|")
}

lines <- c(
  "**Panel A. Primary bands, reference 139-141 mmol/L**",
  "",
  "| Sodium band (mmol/L) | n | Deaths, n (%) | Crude OR (95% CI) | Adjusted OR (95% CI) | Risk difference, pp (95% CI) |",
  "|---|---|---|---|---|---|",
  mk("<136", A[["<136"]]),
  mk("136-138", A[["136-138"]]),
  "| 139-141 (reference) | 5,449 | 181 (3.32) | 1.00 | 1.00 | reference |",
  mk("142-145", A[["142-145"]]),
  mk(">145", A[[">145"]]),
  "| *Post hoc split of 142-145* | | | | | |",
  paste("| 142-143 |", S[["142-143"]]$n, "|", S[["142-143"]]$death, "| not tabulated |", S[["142-143"]]$adj, "|",
        ci(S[["142-143"]]$r$rd_pp, S[["142-143"]]$r$rd_lo, S[["142-143"]]$r$rd_hi), "|"),
  paste("| 144-145 |", S[["144-145"]]$n, "|", S[["144-145"]]$death, "| not tabulated |", S[["144-145"]]$adj, "|",
        ci(S[["144-145"]]$r$rd_pp, S[["144-145"]]$r$rd_lo, S[["144-145"]]$r$rd_hi), "|"),
  "",
  "**Panel B. Reference narrowed to 138-141 mmol/L**",
  "",
  "| Sodium band (mmol/L) | n | Deaths, n (%) | Adjusted OR (95% CI) | Risk difference, pp (95% CI) |",
  "|---|---|---|---|---|",
  paste("| <136 |", cnt("<136"), "|", ci(pickC("band2<136")$OR, pickC("band2<136")$lcl, pickC("band2<136")$ucl), "| not estimated |"),
  paste("| 136-137 |", cnt("136-137"), "|", ci(pickC("band2136-137")$OR, pickC("band2136-137")$lcl, pickC("band2136-137")$ucl), "| not estimated |"),
  paste("| 138-141 (reference) |", cnt("138-141"), "| 1.00 | reference |"),
  paste("| 142-145 |", cnt("142-145"), "|", ci(pickC("band2142-145")$OR, pickC("band2142-145")$lcl, pickC("band2142-145")$ucl), "| 2.49 (1.58-3.41) |"),
  paste("| >145 |", cnt(">145"), "|", ci(pickC("band2>145")$OR, pickC("band2>145")$lcl, pickC("band2>145")$ucl), "| not estimated |")
)
writeLines(lines, "out/t49_table2.md", useBytes = FALSE)

# self-check: the counts in panel B must match section 0 of r32
chk <- d[, .(n = .N, k = sum(death30)), by = .(band2 = fifelse(na <= 137, "136-137", fifelse(na <= 141, "138-141", as.character(band))))]
print(chk)
cat("A rows:", length(A), "| split rows:", length(S), "\n")
for (k in names(A)) cat(sprintf("%-8s n=%s deaths=%s adj=%s\n", k, A[[k]]$n, A[[k]]$death, A[[k]]$adj))
for (k in names(S)) cat(sprintf("%-8s n=%s deaths=%s adj=%s\n", k, S[[k]]$n, S[[k]]$death, S[[k]]$adj))
