IF OBJECT_ID('dbo.orders') IS NOT NULL DROP TABLE dbo.orders;
IF OBJECT_ID('dbo.customers') IS NOT NULL DROP TABLE dbo.customers;
GO
CREATE TABLE dbo.customers (
    id INT NOT NULL PRIMARY KEY,
    name NVARCHAR(100) NOT NULL,
    country CHAR(2) NOT NULL,
    updated_at DATETIME2(3) NOT NULL
);
CREATE TABLE dbo.orders (
    id INT NOT NULL PRIMARY KEY,
    customer_id INT NOT NULL REFERENCES dbo.customers(id),
    amount DECIMAL(12,2) NOT NULL,
    status VARCHAR(20) NOT NULL,
    updated_at DATETIME2(3) NOT NULL
);
CREATE INDEX ix_orders_updated_at ON dbo.orders(updated_at);
CREATE INDEX ix_customers_updated_at ON dbo.customers(updated_at);
GO
