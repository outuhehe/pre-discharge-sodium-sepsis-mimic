library(testthat)
library(data.table)

# F-14: key assertions kept under testthat. Run from the project root with
#   Rscript tests/testthat.R
# The tests read out/t1_pf.rds (written by R/01_build_first_hosp_panel.R).
# Expected values come from the analysis outputs, not from the manuscript;
# changing a number here means changing the output first and saying why in the commit.

proj <- Sys.getenv("MIMIC_PROJ", unset = ".")
pf <- as.data.table(readRDS(file.path(proj, "out", "t1_pf.rds")))
# The B46 primary model carries 11 covariates; discharge disposition is out.
f_adj <- as.formula(paste("death30 ~ band +",
                          paste(c("anchor_age", "gender_m", "charlson", "sofa_max",
                                  "vent_invasive", "vent_noninvasive", "rrt_any",
                                  "careunit_grp", "los_hosp", "cr", "hb"),
                                collapse = " + ")))

test_that("panel row count and uniqueness", {
  expect_equal(nrow(pf), 18467L)
  expect_equal(anyDuplicated(pf$hadm_id), 0L)
  expect_equal(uniqueN(pf$subject_id), 18467L)
})

test_that("band labels and counts of the shipped panel", {
  # The panel carries the five bands cut at the 139-141 reference. The 138-141
  # frame is cut inside the B46 scripts from the numeric column, not here.
  expect_setequal(unique(as.character(pf$band)),
                  c("<136", "136-138", "139-141", "142-145", ">145"))
  expect_equal(sum(is.na(pf$band)), 0L)
  expect_equal(as.integer(table(pf$band)[["139-141"]]), 5449L)
  expect_equal(sum(pf$band == "<136"), 3839L)
  expect_equal(sum(pf$band == ">145"), 607L)
})

test_that("missing counts and the complete-case set", {
  expect_equal(sum(is.na(pf$cr)), 190L)
  expect_equal(sum(is.na(pf$hb)), 1695L)
  cc <- pf[!is.na(cr) & !is.na(hb)]
  expect_equal(nrow(cc), 16694L)
  expect_equal(sum(cc$death30), 782L)
})

test_that("covariates stay inside reportable ranges", {
  # Five discharge creatinine values below 0.2 (minimum 0.1) are kept as recorded,
  # not truncated; changing this counts as a data-layer change.
  expect_true(all(pf$cr >= 0.1 & pf$cr <= 20, na.rm = TRUE))
  expect_equal(sum(pf$cr < 0.2, na.rm = TRUE), 5L)
  expect_true(all(pf$hb >= 2 & pf$hb <= 25, na.rm = TRUE))
  expect_true(all(pf$anchor_age >= 18 & pf$anchor_age <= 91))
  expect_true(all(pf$los_hosp > 0))
  expect_true(all(pf$death30 %in% c(0L, 1L)))
})

test_that("events per parameter of the 11-covariate model", {
  cc <- pf[!is.na(cr) & !is.na(hb)]
  mm <- model.matrix(f_adj, data = cc)
  expect_equal(ncol(mm), 20L)
  expect_equal(round(sum(cc$death30) / ncol(mm), 1), 39.1)
})

test_that("primary estimate matches the refit output", {
  f <- file.path(proj, "out", "refit_primary.csv")
  skip_if_not(file.exists(f), "out/refit_primary.csv is not present")
  r <- fread(f)
  row <- r[model == "A: ref 138-141, no disposition" & level == "142-145"]
  skip_if(nrow(row) == 0, "no 142-145 row for model A in refit_primary.csv")
  expect_equal(round(row$OR, 2), 1.45)
  expect_equal(round(row$lo, 2), 1.17)
  expect_equal(round(row$hi, 2), 1.79)
})
