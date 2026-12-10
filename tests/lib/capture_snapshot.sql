-- =============================================================================
-- Test Library: Capture exact pre-fix snapshot of all 9 business tables
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

IF SCHEMA_ID(N'snapshot') IS NULL
    EXEC(N'CREATE SCHEMA snapshot;');
GO

DROP TABLE IF EXISTS snapshot.Payments;
DROP TABLE IF EXISTS snapshot.InvoiceLines;
DROP TABLE IF EXISTS snapshot.Invoices;
DROP TABLE IF EXISTS snapshot.MeterReads;
DROP TABLE IF EXISTS snapshot.AccountIcpLinks;
DROP TABLE IF EXISTS snapshot.Icps;
DROP TABLE IF EXISTS snapshot.Accounts;
DROP TABLE IF EXISTS snapshot.Tariffs;
DROP TABLE IF EXISTS snapshot.Customers;

SELECT * INTO snapshot.Customers       FROM dbo.Customers;
SELECT * INTO snapshot.Tariffs         FROM dbo.Tariffs;
SELECT * INTO snapshot.Accounts        FROM dbo.Accounts;
SELECT * INTO snapshot.Icps            FROM dbo.Icps;
SELECT * INTO snapshot.AccountIcpLinks FROM dbo.AccountIcpLinks;
SELECT * INTO snapshot.MeterReads      FROM dbo.MeterReads;
SELECT * INTO snapshot.Invoices        FROM dbo.Invoices;
SELECT * INTO snapshot.InvoiceLines    FROM dbo.InvoiceLines;
SELECT * INTO snapshot.Payments        FROM dbo.Payments;

PRINT 'SNAPSHOT CAPTURED: 9 business tables copied to snapshot.*';
GO
