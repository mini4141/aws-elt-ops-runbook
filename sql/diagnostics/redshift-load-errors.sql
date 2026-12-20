-- Redshift Serverless: COPY history (use after a failed load task).
SELECT * FROM sys_load_history ORDER BY start_time DESC LIMIT 20;
-- Detail of a failed COPY: SELECT * FROM sys_load_error_detail ORDER BY start_time DESC LIMIT 20;
