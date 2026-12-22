-- 09_prereq_eicu.sql
-- Purpose: fail fast, with a readable message, when the eicu database does not hold the
--          relations the external-validation stage reads. Runs before the cohort build.
-- Requires: nothing but a connection to the eicu database.
-- Output:   one line per required relation, then a patient-count fingerprint.
-- Exit:     non-zero (ON_ERROR_STOP) if any relation is missing.
--
-- The external validation uses eICU-CRD v2.0 only; no derived schema is needed here.

\echo '=== Prerequisite check: eicu database ==='

DO $$
DECLARE
  missing text;
BEGIN
  SELECT string_agg(v.s || '.' || v.t, ', ' ORDER BY v.t) INTO missing
  FROM (VALUES
    ('eicu_crd', 'patient'),
    ('eicu_crd', 'lab'),
    ('eicu_crd', 'diagnosis'),
    ('eicu_crd', 'apachepatientresult')
  ) AS v(s, t)
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = v.s AND c.relname = v.t
  );

  IF missing IS NOT NULL THEN
    RAISE EXCEPTION
      'missing required relation(s) in the eicu database: %. Read REPRODUCE.md section 2: import eICU-CRD v2.0 into schema eicu_crd.',
      missing;
  END IF;
  RAISE NOTICE 'all 4 required relations present';
END $$;

\echo '=== Patient-count fingerprint ==='
SELECT 'eicu_crd.patient' AS relation, 200859 AS expected, count(*) AS actual,
       CASE WHEN count(*) = 200859 THEN 'OK' ELSE 'MISMATCH: different eICU release or a partial load' END AS verdict
FROM eicu_crd.patient;
