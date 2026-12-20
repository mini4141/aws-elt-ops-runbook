-- Index usage on the source tables (is the watermark index used?).
SELECT OBJECT_NAME(i.object_id) AS table_name, i.name AS index_name,
       ISNULL(s.user_seeks, 0) AS seeks, ISNULL(s.user_scans, 0) AS scans
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats s ON s.object_id = i.object_id AND s.index_id = i.index_id AND s.database_id = DB_ID()
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.name IS NOT NULL
ORDER BY table_name, index_name;
