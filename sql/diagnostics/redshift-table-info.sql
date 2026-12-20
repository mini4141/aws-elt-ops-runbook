-- Redshift Serverless: table sizes, distribution and sort keys.
SELECT "schema", "table", diststyle, sortkey1, tbl_rows, size AS size_mb
FROM svv_table_info
WHERE "schema" IN ('elt_raw', 'analytics_marts')
ORDER BY "schema", "table";
