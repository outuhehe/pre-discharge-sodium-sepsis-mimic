-- r42_itemid_crosscheck: verify that the 19 hard-coded laboratory itemids in
-- sql/11_dlab_dis_lab.sql still resolve to the expected concept in the locally
-- loaded MIMIC-IV v3.1 d_labitems dictionary.
-- Run: psql -d mimic -f <this file>
\pset border 2
\echo '=== A) dictionary mapping for the 19 itemids (v3.1 d_labitems) ==='
WITH ids(itemid) AS (VALUES
  (50983),(50902),(50882),(50868),(50862),(50912),(51244),(51245),(51222),
  (50863),(50927),(50861),(50885),(51301),(51265),(51256),(50813),(50893),(51006))
SELECT ids.itemid,
       coalesce(d.label,  '*** NOT IN D_LABITEMS ***') AS label,
       coalesce(d.fluid,  '-') AS fluid,
       coalesce(d.category,'-') AS category,
       d.label IS NOT NULL AS resolved
FROM ids LEFT JOIN mimiciv_hosp.d_labitems d USING (itemid)
ORDER BY ids.itemid;

\echo ''
\echo '=== B) how many of the 19 are missing from the dictionary (must be 0) ==='
WITH ids(itemid) AS (VALUES
  (50983),(50902),(50882),(50868),(50862),(50912),(51244),(51245),(51222),
  (50863),(50927),(50861),(50885),(51301),(51265),(51256),(50813),(50893),(51006))
SELECT count(*) AS n_itemids,
       count(d.itemid) AS n_resolved,
       count(*) - count(d.itemid) AS n_missing
FROM ids LEFT JOIN mimiciv_hosp.d_labitems d USING (itemid);

\echo ''
\echo '=== C) dictionary size fingerprint (v3.1) ==='
SELECT count(*) AS n_d_labitems_rows FROM mimiciv_hosp.d_labitems;

\echo ''
\echo '=== D) itemids actually present in the discharge-window extract (work_dlab.dis_lab) ==='
SELECT itemid, count(*) AS n_hadm, min(valueuom) AS uom_min, max(valueuom) AS uom_max
FROM work_dlab.dis_lab
GROUP BY itemid
ORDER BY itemid;

\echo ''
\echo '=== E) what the analysis actually uses: sodium / creatinine / haemoglobin ==='
SELECT itemid, count(*) AS n_hadm
FROM work_dlab.dis_lab
WHERE itemid IN (50983, 50912, 51222)
GROUP BY itemid
ORDER BY itemid;
