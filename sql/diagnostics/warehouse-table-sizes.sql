-- PostgreSQL (local warehouse): rows and size of the raw and mart tables.
SELECT schemaname, relname, n_live_tup AS approx_rows, pg_size_pretty(pg_total_relation_size(relid)) AS total_size
FROM pg_stat_user_tables
WHERE schemaname IN ('elt_raw', 'analytics_marts')
ORDER BY schemaname, relname;
