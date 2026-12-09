# 90_table3_eicu.R -- independent Table 3 for the eICU-CRD direction check.
# It reads the eICU cohort, refits the two frames, computes Newcombe risk
# differences for every non-reference band, and writes CSV and Markdown.
suppressPackageStartupMessages({ library(data.table); library(sandwich) })
source("R/00_config.R")

d <- fread(file.path(DIR_OUT, "e1_eicu_cohort.csv"), encoding = "UTF-8",
           na.strings = c("", "NA", "NULL"))
d[, male := as.integer(gender == "M")]

d[, bandND := fcase(
  is.na(na_last), NA_character_,
  na_last <  136, "<136",
  na_last <  138, "136-137",
  na_last <  142, "138-141",
  na_last <= 145, "142-145",
  default = ">145")]
d[, bandO := fcase(
  is.na(na_last), NA_character_,
  na_last <  136, "<136",
  na_last <  139, "136-138",
  na_last <  142, "139-141",
  na_last <= 145, "142-145",
  default = ">145")]
d[, bandND := factor(bandND, levels = c("<136", "136-137", "138-141", "142-145", ">145"))]
d[, bandND := relevel(bandND, ref = "138-141")]
d[, bandO := factor(bandO, levels = c("<136", "136-138", "139-141", "142-145", ">145"))]
d[, bandO := relevel(bandO, ref = "139-141")]

COV_E <- c("age_n", "male", "apache_aps", "icu_los_d")

fit <- function(expo) {
  cc <- d[complete.cases(d[, c(expo, COV_E, "death28", "hospitalid"), with = FALSE])]
  m  <- glm(as.formula(paste("death28 ~", expo, "+", paste(COV_E, collapse = " + ")),
                      env = environment()), data = cc, family = binomial)
  b  <- summary(m)$coefficients
  idx <- grep(paste0("^", expo), rownames(b))
  v  <- vcovCL(m, cluster = ~ hospitalid, type = "HC1")
  se <- sqrt(diag(v))[rownames(b)[idx]]
  data.table(term = sub(paste0("^", expo), "", rownames(b)[idx]),
             OR = exp(b[idx, 1]), lo = exp(b[idx, 1] - 1.96 * se),
             hi = exp(b[idx, 1] + 1.96 * se), p_cl = 2 * pnorm(-abs(b[idx, 1] / se)))
}

rd_tab <- function(bv, ref) {
  x <- d[!is.na(get(bv)), .(n = .N, d = sum(death28)), by = bv]
  setnames(x, bv, "band")
  p2 <- x[band == ref, d / n]; n2 <- x[band == ref, n]
  ref_row <- data.table(band = ref, n = x[band == ref, n], d = x[band == ref, d],
                        rd = 0, rdlo = 0, rdhi = 0)
  out <- x[band != ref]
  out[, `:=`(p = p2, nref = n2)]
  out[, rd := 100 * (d / n - p)]
  out[, l1 := d / n - 1.96 * sqrt((d / n) * (1 - d / n) / n)]
  out[, u1 := d / n + 1.96 * sqrt((d / n) * (1 - d / n) / n)]
  out[, l2 := p - 1.96 * sqrt(p * (1 - p) / nref)]
  out[, u2 := p + 1.96 * sqrt(p * (1 - p) / nref)]
  out[, rdlo := 100 * ((d / n - p) - sqrt((d / n - l1)^2 + (u2 - p)^2))]
  out[, rdhi := 100 * ((d / n - p) + sqrt((u1 - d / n)^2 + (p - l2)^2))]
  out <- out[, .(band, n, d, rd, rdlo, rdhi)]
  out <- out[order(match(band, c("<136", "136-137", "136-138", "138-141", "139-141", "142-145", ">145")))]
  rbind(ref_row, out, use.names = TRUE)
}

fmt_or <- function(or, lo, hi, ref) {
  ifelse(ref, "1.00 (reference)", sprintf("%.2f (%.2f-%.2f)", or, lo, hi))
}
fmt_rd <- function(rd, lo, hi, ref) {
  ifelse(ref, "0.00 (reference)", sprintf("%.2f (%.2f to %.2f)", rd, lo, hi))
}

build_frame <- function(bv, ref, label, order_levels) {
  counts <- d[!is.na(get(bv)), .(n = .N, d = sum(death28)), by = bv]
  setnames(counts, bv, "band")
  counts[, mortality := round(100 * d / n, 2)]
  ors <- fit(bv)
  rd <- rd_tab(bv, ref)
  z <- merge(counts, rd, by = c("band", "n", "d"), all.x = TRUE, sort = FALSE)
  z <- merge(z, ors, by.x = "band", by.y = "term", all.x = TRUE, sort = FALSE)
  z[, ref := band == ref]
  z[, `:=`(frame = label,
           OR_txt = fmt_or(OR, lo, hi, ref),
           RD_txt = fmt_rd(rd, rdlo, rdhi, ref))]
  z <- z[order(match(as.character(band), order_levels))]
  z[, .(frame, band, n, deaths = d, mortality, OR, lo, hi, rd, rdlo, rdhi, OR_txt, RD_txt)]
}

nd <- build_frame("bandND", "138-141", "Reference 138-141 (primary frame)",
                  c("<136", "136-137", "138-141", "142-145", ">145"))
ol <- build_frame("bandO", "139-141", "Reference 139-141 (frame of the earlier version)",
                  c("<136", "136-138", "139-141", "142-145", ">145"))
tab <- rbind(nd, ol, use.names = TRUE)

stopifnot(nrow(d) == 7619L, sum(d$death28) == 405L, uniqueN(d$hospitalid) == 192L)
fwrite(tab, file.path(DIR_OUT, "table3_eicu.csv"))

md <- c(
  "| Band (mmol/L) | n | Deaths | Mortality (%) | Adjusted OR (95% CI) | RD vs reference (pp) |",
  "|---|---|---|---|---|---|")
for (fr in unique(tab$frame)) {
  md <- c(md, paste0("| ", fr, " | | | | | |"))
  z <- tab[frame == fr]
  for (i in seq_len(nrow(z))) {
    md <- c(md, sprintf("| %s | %s | %d | %.2f | %s | %s |",
                        z$band[i], format(z$n[i], big.mark = ","), z$deaths[i],
                        z$mortality[i], z$OR_txt[i], z$RD_txt[i]))
  }
}
writeLines(md, file.path(DIR_OUT, "table3_eicu.md"))

cat("table3_eicu.csv / .md written\n")
print(tab[, .(frame, band, n, deaths, OR_txt, RD_txt)])