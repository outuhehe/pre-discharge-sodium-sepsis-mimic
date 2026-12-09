-- dlab_14_home_low.sql
-- Purpose: T-1 follow-up run, first-admission level, home subgroup, <136 vs reference 139-141: 2x2 and unadjusted OR
-- Background: the asymmetry sentence in the main text previously had only the hadm-level 2.98 (2.08-4.28), inconsistent with the main analysis unit
-- Discipline: unadjusted OR only; 70 events against 21 columns gives EPV about 3.3, so no full covariate adjustment
SET statement_timeout = '600s';

\echo '=== A) 2x2 table (first-admission level, home, <136 vs 139-141) ==='
WITH b AS (
    SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
    FROM work_dlab.t1_pf
    WHERE is_home AND band IN ('<136','139-141')
    GROUP BY band
)
SELECT MAX(CASE WHEN band='<136'    THEN n END)::int AS n_exposed,
       MAX(CASE WHEN band='<136'    THEN d END)::int AS ev_exposed,
       MAX(CASE WHEN band='139-141' THEN n END)::int AS n_ref,
       MAX(CASE WHEN band='139-141' THEN d END)::int AS ev_ref
FROM b;

\echo '=== B) Unadjusted OR with 95% CI (Woolf) ==='
WITH b AS (
    SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
    FROM work_dlab.t1_pf
    WHERE is_home AND band IN ('<136','139-141')
    GROUP BY band
), x AS (
    SELECT MAX(CASE WHEN band='<136'    THEN n END) AS n1,
           MAX(CASE WHEN band='<136'    THEN d END) AS d1,
           MAX(CASE WHEN band='139-141' THEN n END) AS n0,
           MAX(CASE WHEN band='139-141' THEN d END) AS d0
    FROM b
)
SELECT d1::int AS ev_exp, (n1-d1)::int AS nonev_exp,
       d0::int AS ev_ref, (n0-d0)::int AS nonev_ref,
       ROUND(((d1/(n1-d1))/(d0/(n0-d0)))::numeric, 3) AS crude_OR,
       ROUND(exp(ln((d1/(n1-d1))/(d0/(n0-d0)))
             - 1.96*sqrt(1/d1 + 1/(n1-d1) + 1/d0 + 1/(n0-d0)))::numeric, 3) AS OR_lo,
       ROUND(exp(ln((d1/(n1-d1))/(d0/(n0-d0)))
             + 1.96*sqrt(1/d1 + 1/(n1-d1) + 1/d0 + 1/(n0-d0)))::numeric, 3) AS OR_hi,
       ROUND(100.0*d1/n1, 2) AS pct_exp,
       ROUND(100.0*d0/n0, 2) AS pct_ref
FROM x;

\echo '=== C) Assertion 1: denominator matches the first-admission level (18,467 overall; 9,035 home) ==='
SELECT (SELECT count(*) FROM work_dlab.t1_pf)                            AS n_all,
       (SELECT count(*) FROM work_dlab.t1_pf WHERE is_home)              AS n_home,
       (SELECT count(*) FROM work_dlab.t1_pf WHERE is_home
          AND band IN ('<136','139-141'))                                AS n_2x2,
       CASE WHEN (SELECT count(*) FROM work_dlab.t1_pf) = 18467
             AND (SELECT count(*) FROM work_dlab.t1_pf WHERE is_home) = 9035
            THEN 'PASS' ELSE 'FAIL' END AS assert_denominator;

\echo '=== D) Assertion 2: event count (<136 should be 70) ==='
SELECT band, count(*)::int AS n, sum(death30)::int AS d30,
       CASE WHEN band='<136' AND sum(death30)=70 THEN 'PASS (70)'
            WHEN band='139-141' AND sum(death30)=27 THEN 'PASS (27)'
            ELSE 'CHECK' END AS assert_events
FROM work_dlab.t1_pf
WHERE is_home AND band IN ('<136','139-141')
GROUP BY band ORDER BY band;

\echo '=== E) Comparator: the same cell at hadm level (documents the unit difference, not reported in the main text) ==='
WITH b AS (
    SELECT band, count(*)::numeric AS n, sum(death30)::numeric AS d
    FROM work_dlab.t1_home
    WHERE is_home AND band IN ('<136','139-141')
    GROUP BY band
), x AS (
    SELECT MAX(CASE WHEN band='<136'    THEN n END) AS n1,
           MAX(CASE WHEN band='<136'    THEN d END) AS d1,
           MAX(CASE WHEN band='139-141' THEN n END) AS n0,
           MAX(CASE WHEN band='139-141' THEN d END) AS d0
    FROM b
)
SELECT n1::int AS n_exp, d1::int AS ev_exp, n0::int AS n_ref, d0::int AS ev_ref,
       ROUND(((d1/(n1-d1))/(d0/(n0-d0)))::numeric, 3) AS hadm_level_OR
FROM x;
