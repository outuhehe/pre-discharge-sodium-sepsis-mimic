library(testthat)

# Run from the project root: Rscript tests/testthat.R
# Resolve the root before test_dir() changes the working directory; otherwise
# the test files resolve out/ relative to tests/testthat and the panel is missing.
if (!nzchar(Sys.getenv("MIMIC_PROJ"))) {
  Sys.setenv(MIMIC_PROJ = normalizePath(".", winslash = "/", mustWork = TRUE))
}
root <- Sys.getenv("MIMIC_PROJ")
setwd(root)
test_dir(file.path(root, "tests", "testthat"), reporter = "summary")