-- Redshift Serverless: COPY history and errors (use after a failed load task).
SELECT l.table_id, l.table_name, l.status, l.file_name, l.rows_inserted
FROM sys_load_history l
ORDER BY l.start_time DESC
LIMIT 20;
-- SELECT * FROM sys_load_error_detail ORDER BY start_time DESC LIMIT 20;
