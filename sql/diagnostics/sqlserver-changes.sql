-- Newest change per source table (is the source still producing data?).
SELECT 'orders' AS table_name, COUNT(*) AS row_count, MAX(updated_at) AS newest FROM dbo.orders
UNION ALL
SELECT 'customers', COUNT(*), MAX(updated_at) FROM dbo.customers;
