-- 1,000 customers and 10,000 orders, spread over the last 7 days (deterministic).
WITH n AS (
    SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.customers (id, name, country, updated_at)
SELECT i, CONCAT('Customer ', i), CHOOSE((i % 5) + 1, 'AU', 'NZ', 'SG', 'US', 'DE'),
       DATEADD(MINUTE, -(i * 7), SYSUTCDATETIME())
FROM n;
GO
WITH n AS (
    SELECT TOP (10000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.orders (id, customer_id, amount, status, updated_at)
SELECT i, (i * 37) % 1000 + 1, CAST(((i * 7919) % 49900) / 100.0 + 5 AS DECIMAL(12,2)),
       CHOOSE((i % 4) + 1, 'placed', 'paid', 'shipped', 'cancelled'),
       DATEADD(MINUTE, -(i % 10000), SYSUTCDATETIME())
FROM n;
GO
