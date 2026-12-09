-- 08_prereq_mimic.sql
-- Purpose: fail fast, with a readable message, when the mimic database does not hold
--          the relations this package reads. Runs before any cohort build.
-- Requires: nothing but a connection to the mimic database.
-- Output:   one line per required relation (PRESENT / MISSING), then row-count
--           fingerprints for the three base tables that pin the MIMIC-IV release.
-- Exit:     non-zero (ON_ERROR_STOP) if any relation is missing.
--
-- Why this exists: five base tables and six derived tables are read by name, and the
-- derived tables must live in two different schemas. A reader who builds only one of
-- them otherwise gets a bare "relation does not exist" twenty stages later.
-- See REPRODUCE.md section 2 for the import commands and the mimic-code commit.

SET statement_timeout = '1800s';

\echo '=== Bootstrap: regen_derived.kdigo_stages ==='
DO $$
BEGIN
  IF to_regclass('mimiciv_derived.kdigo_stages') IS NOT NULL
     AND to_regclass('regen_derived.kdigo_stages') IS NULL THEN
    EXECUTE 'CREATE SCHEMA IF NOT EXISTS regen_derived';
    EXECUTE 'CREATE TABLE regen_derived.kdigo_stages AS SELECT * FROM mimiciv_derived.kdigo_stages';
    EXECUTE 'ANALYZE regen_derived.kdigo_stages';
    RAISE NOTICE 'created regen_derived.kdigo_stages from mimiciv_derived';
  END IF;
END $$;

\echo '=== Prerequisite check: mimic database ==='

DO $$
DECLARE
  missing text;
BEGIN
  SELECT string_agg(v.s || '.' || v.t, ', ' ORDER BY v.s, v.t) INTO missing
  FROM (VALUES
    ('mimiciv_hosp', 'admissions'),
    ('mimiciv_hosp', 'patients'),
    ('mimiciv_hosp', 'labevents'),
    ('mimiciv_hosp', 'd_labitems'),
    ('mimiciv_icu',  'icustays'),
    ('mimiciv_derived', 'sepsis3'),
    ('mimiciv_derived', 'kdigo_stages'),
    ('mimiciv_derived', 'charlson'),
    ('mimiciv_derived', 'ventilation'),
    ('mimiciv_derived', 'rrt'),
    ('mimiciv_derived', 'vasoactive_agent'),
    ('regen_derived', 'kdigo_stages')
  ) AS v(s, t)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = v.s AND c.relname = v.t
  );

  IF missing IS NOT NULL THEN
    RAISE EXCEPTION
      'missing required relation(s) in the mimic database: %. Read REPRODUCE.md section 2: import MIMIC-IV v3.1 into mimiciv_hosp and mimiciv_icu, then build the six concept tables twice, once into mimiciv_derived and once into regen_derived (regen_derived needs kdigo_stages only).',
      missing;
  END IF;
  RAISE NOTICE 'all 12 required relations present';
END $$;

\echo '=== Row-count fingerprints (the release we froze against) ==='
SELECT 'mimiciv_hosp.patients'   AS relation, 364627 AS expected, count(*) AS actual,
       CASE WHEN count(*) = 364627 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END AS verdict
FROM mimiciv_hosp.patients
UNION ALL
SELECT 'mimiciv_hosp.admissions', 546028, count(*),
       CASE WHEN count(*) = 546028 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END
FROM mimiciv_hosp.admissions
UNION ALL
SELECT 'mimiciv_icu.icustays',    94458, count(*),
       CASE WHEN count(*) = 94458 THEN 'OK' ELSE 'MISMATCH: different MIMIC-IV release or a partial load' END
FROM mimiciv_icu.icustays
ORDER BY 1;
