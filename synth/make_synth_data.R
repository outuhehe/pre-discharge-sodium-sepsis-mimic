# ============================================================
# make_synth_data.R  --  synthetic demo panel generator (runs without MIMIC access)
#
# Input: synth/schema.csv (name/type/missing rate/min-p50-max),
#        synth/schema_levels.csv (levels and shares of character columns),
#        synth/schema_bands.csv (band margins)
#        All three are aggregates exported from the data dictionary by synth/make_schema.R
#        and contain no individual patient record.
#
# Output: a data.table with exactly the 20 columns of out/t1_pf.csv.
#
# Discipline: the association in the synthetic data is a planted effect hard-coded in this script,
#           not fitted from the real data, so any OR produced on this panel
#           only confirms the code path and must never be quoted as a paper result.
# ============================================================
suppressPackageStartupMessages(library(data.table))

# ---- planted effects (log-OR scale; editing here edits the truth of the demo data) ----
# band effects use 138-141 as the reference
BAND_LOGOR <- c("<136" = 0.35, "136-137" = 0.15, "138-141" = 0.00,
                "142-145" = 0.55, ">145" = 0.85)
# continuous covariates get a per-1-SD effect, so unit differences cannot push the linear predictor to extremes
COV_BETA <- c(age_z = 0.30, charlson_z = 0.25, sofa_z = 0.30,
              los_z = 0.20, cr_logz = 0.25, hb_z = -0.25,
              gender_m = 0.15, vent_invasive = 0.50, vent_noninvasive = 0.25,
              rrt_any = 0.35, is_home = -0.50)

read_schema <- function(dir = "synth") {
  list(
    vars   = fread(file.path(dir, "schema.csv"), encoding = "UTF-8"),
    levels = fread(file.path(dir, "schema_levels.csv"), encoding = "UTF-8"),
    bands  = fread(file.path(dir, "schema_bands.csv"), encoding = "UTF-8")
  )
}

# piecewise-linear inverse-CDF sampling over the min / p50 / max anchors:
# the distribution shape is not assumed, but the range and the quantile positions match the real panel.
anchored_draw <- function(n, lo, mid, hi, jitter = 0.08) {
  u <- stats::runif(n)
  x <- stats::approx(c(0, 0.5, 1), c(lo, mid, hi), xout = u, rule = 2)$y
  span <- hi - lo
  x + stats::rnorm(n, 0, jitter * span)
}

pick_level <- function(n, lv, var) {
  p <- lv[variable == var]
  sample(p$level, n, replace = TRUE, prob = p$share)
}

make_band <- function(n, bands, levels_band) {
  b <- sample(bands$band, n, replace = TRUE, prob = bands$share)
  factor(b, levels = levels_band)
}

careunit_group <- function(x) {
  data.table::fifelse(
    grepl("MICU/SICU|Medical/Surgical", x), "MICU_SICU",
    data.table::fifelse(grepl("SICU|Surgery/Trauma|Trauma SICU", x), "SICU",
      data.table::fifelse(grepl("CVICU|Coronary|Cardiac", x), "CVICU_CCU",
        data.table::fifelse(grepl("Neuro", x), "NEURO",
          data.table::fifelse(grepl("MICU|Medical Intensive", x), "MICU", "OTHER")))))
}

make_synth_panel <- function(n = 12000L, seed = 20261207L,
                             band_levels = c("<136", "136-137", "138-141",
                                             "142-145", ">145"),
                             target_rate = 0.06,
                             schema = read_schema()) {
  set.seed(seed)
  v <- schema$vars
  get1 <- function(nm, fld) as.numeric(v[variable == nm][[fld]])

  dt <- data.table(
    subject_id = seq_len(n),
    hadm_id    = seq_len(n) * 10L + 7L,
    band       = make_band(n, schema$bands, band_levels),
    anchor_age = round(anchored_draw(n, get1("anchor_age", "min"), get1("anchor_age", "p50"),
                                     get1("anchor_age", "max"))),
    gender     = pick_level(n, schema$levels, "gender"),
    sofa_max   = round(anchored_draw(n, get1("sofa_max", "min"), get1("sofa_max", "p50"),
                                     get1("sofa_max", "max"))),
    los_hosp   = round(anchored_draw(n, get1("los_hosp", "min"), get1("los_hosp", "p50"),
                                     get1("los_hosp", "max")), 2),
    los_icu    = round(anchored_draw(n, 0.05, 2.5, 40, jitter = 0.1), 2),
    cr         = round(anchored_draw(n, get1("cr", "min"), get1("cr", "p50"),
                                     get1("cr", "max")), 2),
    hb         = round(anchored_draw(n, get1("hb", "min"), get1("hb", "p50"),
                                     get1("hb", "max")), 2),
    first_careunit = pick_level(n, schema$levels, "first_careunit"),
    charlson   = round(anchored_draw(n, get1("charlson", "min"), get1("charlson", "p50"),
                                     get1("charlson", "max"))),
    vent_invasive    = as.integer(stats::runif(n) < 0.32),
    vent_noninvasive = as.integer(stats::runif(n) < 0.18),
    rrt_any          = as.integer(stats::runif(n) < 0.09)
  )

  # na: shift in the same direction as the real panel (lower for low sodium, higher above 145)
  na_shift <- c("<136" = -8, "136-137" = -3, "138-141" = 0,
                "142-145" = 2.5, ">145" = 6)
  dt[, na := round(140 + na_shift[as.character(band)] + stats::rnorm(n, 0, 3.2))]
  dt[band == "138-141", na := pmin(pmax(na, 139L), 141L)]
  dt[band == "142-145", na := pmin(pmax(na, 142L), 145L)]
  dt[band == "136-137", na := pmin(pmax(na, 136L), 138L)]
  dt[band == "<136",    na := pmin(na, 135L)]
  dt[band == ">145",    na := pmax(na, 146L)]

  # discharge disposition -> is_home kept consistent with discharge_location
  dt[, discharge_location := pick_level(n, schema$levels, "discharge_location")]
  dt[, is_home := as.integer(discharge_location %in% c("HOME", "HOME HEALTH CARE"))]

  # derived columns (same rules as R/01 and R/03)
  dt[, gender_m     := as.integer(gender == "M")]
  dt[, careunit_grp := factor(careunit_group(first_careunit),
                              levels = c("MICU", "MICU_SICU", "SICU",
                                         "CVICU_CCU", "NEURO", "OTHER"))]

  # ---- linear predictor -> calibration intercept -> binomial events ----
  # continuous variables are standardised first: effects are per SD, so the spread of the linear predictor stays controlled
  z <- function(x) (x - mean(x, na.rm = TRUE)) / stats::sd(x, na.rm = TRUE)
  dt[, age_z      := z(anchor_age)]
  dt[, charlson_z := z(charlson)]
  dt[, sofa_z     := z(sofa_max)]
  dt[, los_z      := z(log1p(pmax(los_hosp, 0.05)))]
  dt[, cr_logz    := z(log(pmax(cr, 0.2)))]
  dt[, hb_z       := z(hb)]
  # standardised values of missing rows are set to 0 (= the mean), so the truth is still set by band and the other covariates
  for (zc in c("age_z", "charlson_z", "sofa_z", "los_z", "cr_logz", "hb_z")) {
    set(dt, which(is.na(dt[[zc]])), zc, 0)
  }

  lp <- BAND_LOGOR[as.character(dt$band)] +
    COV_BETA["age_z"] * dt$age_z +
    COV_BETA["charlson_z"] * dt$charlson_z +
    COV_BETA["sofa_z"] * dt$sofa_z +
    COV_BETA["los_z"] * dt$los_z +
    COV_BETA["cr_logz"] * dt$cr_logz +
    COV_BETA["hb_z"] * dt$hb_z +
    COV_BETA["gender_m"] * dt$gender_m +
    COV_BETA["vent_invasive"] * dt$vent_invasive +
    COV_BETA["vent_noninvasive"] * dt$vent_noninvasive +
    COV_BETA["rrt_any"] * dt$rrt_any +
    COV_BETA["is_home"] * dt$is_home

  calib <- function(b0) mean(stats::plogis(b0 + lp)) - target_rate
  b0 <- stats::uniroot(calib, c(-12, 6))$root
  dt[, death30 := as.integer(stats::runif(n) < stats::plogis(b0 + lp))]
  dt[, c("age_z", "charlson_z", "sofa_z", "los_z", "cr_logz", "hb_z") := NULL]

  # ---- missingness: punch holes column by column at the dictionary rates (cr and hb are the two the main analysis cares about) ----
  # missing_pct is stored as a percentage in schema.csv and converted to a proportion here
  pmiss <- setNames(as.numeric(v$missing_pct) / 100, v$variable)
  dt[, cr := ifelse(stats::runif(n) < pmiss[["cr"]], NA_real_, cr)]
  dt[, hb := ifelse(stats::runif(n) < pmiss[["hb"]], NA_real_, hb)]

  dt[, bun := round(anchored_draw(n, get1("bun", "min"), get1("bun", "p50"),
                                  get1("bun", "max")), 1)]

  setcolorder(dt, c("hadm_id", "subject_id", "death30", "band", "is_home",
                    "discharge_location", "anchor_age", "gender", "sofa_max",
                    "los_hosp", "los_icu", "cr", "hb", "na", "bun",
                    "first_careunit", "charlson", "vent_invasive",
                    "vent_noninvasive", "rrt_any"))

  attr(dt, "intercept") <- b0
  attr(dt, "planted") <- BAND_LOGOR
  dt[]
}