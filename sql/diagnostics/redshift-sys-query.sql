-- Redshift Serverless: recent queries with status and elapsed time (SYS views).
SELECT query_id, user_id, query_type, status, elapsed_time / 1000 AS elapsed_ms, left(query_text, 70) AS query_text
FROM sys_query_history
WHERE start_time > dateadd(hour, -3, getdate()) AND query_text NOT LIKE '%sys_query_history%'
ORDER BY start_time DESC
LIMIT 25;
