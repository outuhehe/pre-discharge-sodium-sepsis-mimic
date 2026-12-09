# Rprofile_pkg.R  -  numeric-format prelude for every R stage in this package.
#
# Loaded automatically because run.bat and run.sh export R_PROFILE_USER to this file.
# It is also safe to source by hand. Two settings, both about reproducibility rather
# than about analysis:
#
#   1. OutDec. R writes "0.85" with options(OutDec = ".") and "0,85" when the locale
#      says so. verify_outputs.py compares decimal strings such as "1.04 (0.85-1.26)"
#      against the frozen reference, so a comma separator fails every check.
#   2. LC_NUMERIC. Same reason, and it also keeps sort order stable for character keys.
#
# Nothing here changes a model, a cohort or a number: only how numbers are printed.

options(OutDec = ".")
invisible(Sys.setlocale("LC_NUMERIC", "C"))
