-- x_compat_views.sql
-- Purpose: optional adapter for readers who already loaded MIMIC-IV under different
--          schema names. It creates the schema names this package reads as views over
--          the reader's own schemas, so the 31 SQL stages run unchanged.
-- When:    only if 08_prereq_mimic.sql reports MISSING relations and the data is
--          present under other names. If the data is already in mimiciv_hosp,
--          mimiciv_icu, mimiciv_derived and regen_derived, skip this file.
-- Usage:   psql -h HOST -p PORT -U USER -d mimic \
--             -v src_hosp=my_hosp -v src_icu=my_icu \
--             -v src_derived=my_derived -v src_regen=my_regen \
--             -f sql/x_compat_views.sql
--
-- The defaults below are placeholders. Edit or pass them; do not leave them as is.
-- Targets are fixed because the analysis SQL names them literally.

\set src_hosp    my_mimiciv_hosp
\set src_icu     my_mimiciv_icu
\set src_derived my_mimiciv_derived
\set src_regen   my_regen_derived

\echo '=== Compatibility views: creating package schema names as views ==='
\echo 'source hosp schema:    :src_hosp'
\echo 'source icu schema:     :src_icu'
\echo 'source derived schema: :src_derived'
\echo 'source regen schema:   :src_regen'

DO $$
DECLARE
  conflict text;
BEGIN
  -- Refuse to shadow a real table: a view with the package name over a table that
  -- already has that name would either fail or mask the reader's own data.
  SELECT string_agg(v.s || '.' || v.t, ', ' ORDER BY v.s, v.t) INTO conflict
  FROM (VALUES
    ('mimiciv_hosp', 'admissions'), ('mimiciv_hosp', 'patients'),
    ('mimiciv_hosp', 'labevents'), ('mimiciv_hosp', 'd_labitems'),
    ('mimiciv_icu', 'icustays'),
    ('mimiciv_derived', 'sepsis3'), ('mimiciv_derived', 'kdigo_stages'),
    ('mimiciv_derived', 'charlson'), ('mimiciv_derived', 'ventilation'),
    ('mimiciv_derived', 'rrt'), ('mimiciv_derived', 'vasoactive_agent'),
    ('regen_derived', 'kdigo_stages')
  ) AS v(s, t)
  WHERE EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = v.s AND c.relname = v.t AND c.relkind = 'r'
  );

  IF conflict IS NOT NULL THEN
    RAISE EXCEPTION 'target name(s) already hold a table: %. Drop the name or load the data under the package schema names instead.', conflict;
  END IF;
END $$;

CREATE SCHEMA IF NOT EXISTS mimiciv_hosp;
CREATE SCHEMA IF NOT EXISTS mimiciv_icu;
CREATE SCHEMA IF NOT EXISTS mimiciv_derived;
CREATE SCHEMA IF NOT EXISTS regen_derived;

CREATE OR REPLACE VIEW mimiciv_hosp.admissions  AS SELECT * FROM :"src_hosp".admissions;
CREATE OR REPLACE VIEW mimiciv_hosp.patients    AS SELECT * FROM :"src_hosp".patients;
CREATE OR REPLACE VIEW mimiciv_hosp.labevents   AS SELECT * FROM :"src_hosp".labevents;
CREATE OR REPLACE VIEW mimiciv_hosp.d_labitems  AS SELECT * FROM :"src_hosp".d_labitems;
CREATE OR REPLACE VIEW mimiciv_icu.icustays     AS SELECT * FROM :"src_icu".icustays;

CREATE OR REPLACE VIEW mimiciv_derived.sepsis3           AS SELECT * FROM :"src_derived".sepsis3;
CREATE OR REPLACE VIEW mimiciv_derived.kdigo_stages      AS SELECT * FROM :"src_derived".kdigo_stages;
CREATE OR REPLACE VIEW mimiciv_derived.charlson          AS SELECT * FROM :"src_derived".charlson;
CREATE OR REPLACE VIEW mimiciv_derived.ventilation       AS SELECT * FROM :"src_derived".ventilation;
CREATE OR REPLACE VIEW mimiciv_derived.rrt               AS SELECT * FROM :"src_derived".rrt;
CREATE OR REPLACE VIEW mimiciv_derived.vasoactive_agent  AS SELECT * FROM :"src_derived".vasoactive_agent;

CREATE OR REPLACE VIEW regen_derived.kdigo_stages        AS SELECT * FROM :"src_regen".kdigo_stages;

\echo '=== Done. Re-run sql/08_prereq_mimic.sql to confirm every relation resolves. ==='
