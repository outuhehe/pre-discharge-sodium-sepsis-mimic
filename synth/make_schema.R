# ============================================================
# make_schema.R  --  from out/data_dictionary.csv and out/t1_pf.csv, extract
#                    five aggregate groups (name + type + quantiles + missing rate + band margins),
#                    written to synth/schema.csv and synth/schema_bands.csv.
# Aggregates only: no individual patient value is written.
# Usage: Rscript synth/make_schema.R   (MIMIC_PROJ must point at the project root)
# ============================================================
suppressPackageStartupMessages(library(data.table))

PROJ <- Sys.getenv("MIMIC_PROJ", unset = NA_character_)
if (is.na(PROJ) || !nzchar(PROJ)) stop("set MIMIC_PROJ first")
PROJ <- normalizePath(PROJ, winslash = "/", mustWork = TRUE)

dd <- fread(file.path(PROJ, "out", "data_dictionary.csv"), encoding = "UTF-8")
pf <- fread(file.path(PROJ, "out", "t1_pf.csv"), encoding = "UTF-8",
            na.strings = c("", "NA", "NULL"), colClasses = "character")

dd <- dd[table == "t1_pf"]
stopifnot(nrow(dd) == ncol(pf))

ROLE <- c(
  hadm_id = "id", subject_id = "id", death30 = "outcome", band = "exposure",
  is_home = "covariate", discharge_location = "aux", anchor_age = "covariate",
  gender = "covariate", sofa_max = "covariate", los_hosp = "covariate",
  los_icu = "aux", cr = "covariate", hb = "covariate", na = "exposure_raw",
  bun = "aux", first_careunit = "covariate", charlon = "covariate",
  charlson = "covariate", vent_invasive = "covariate",
  vent_noninvasive = "covariate", rrt_any = "covariate"
)

out <- data.table(
  variable    = dd$variable,
  dtype       = dd$dtype,
  role        = unname(ROLE[dd$variable]),
  n           = dd$n,
  missing_pct = dd$missing_pct,
  min         = dd$min,
  p50         = dd$p50,
  max         = dd$max,
  unit        = dd$unit,
  defined_in  = sub(paste0("^.*mimic_probe/"), "", dd$defined_in)
)
out[is.na(role), role := "aux"]

# Character columns also record their levels (the value range used when synthesising); level names and shares only, never rows
lv <- rbindlist(lapply(c("gender", "first_careunit", "discharge_location"), function(v) {
  t <- table(pf[[v]], useNA = "no")
  data.table(variable = v, level = names(t), share = round(as.numeric(t) / sum(t), 5))
}))

br <- pf[, .(n = .N), by = band]
br[, share := round(n / sum(n), 5)]
br[, band := factor(band, levels = c("<136", "136-138", "139-141", "142-145", ">145"))]
setorder(br, band)
br[, band := as.character(band)]
br[, death_rate := round(mean(as.numeric(pf$death30), na.rm = TRUE), 5)]

fwrite(out, file.path(PROJ, "synth", "schema.csv"), bom = FALSE)
fwrite(lv,  file.path(PROJ, "synth", "schema_levels.csv"), bom = FALSE)
fwrite(br,  file.path(PROJ, "synth", "schema_bands.csv"), bom = FALSE)

cat(sprintf("schema.csv        %d rows\n", nrow(out)))
cat(sprintf("schema_levels.csv %d rows\n", nrow(lv)))
cat(sprintf("schema_bands.csv  %d rows; overall event rate %.5f\n", nrow(br), br$death_rate[1]))
cat("columns with no role: ", paste(out[is.na(role) | role == "aux", variable], collapse = ", "), "\n")