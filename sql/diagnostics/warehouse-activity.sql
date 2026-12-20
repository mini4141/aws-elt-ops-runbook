-- PostgreSQL (local warehouse): sessions and what they run.
SELECT pid, state, wait_event_type, now() - query_start AS running_for, left(query, 80) AS query
FROM pg_stat_activity
WHERE datname = current_database() AND pid <> pg_backend_pid()
ORDER BY query_start;
