-- =============================================================================
-- Test Library: Assert all 9 business tables match snapshot.* row-for-row
-- Uses bidirectional EXCEPT on every table; throws on any single-cell drift.
-- =============================================================================
USE RimuEnergyBilling;
GO

SET NOCOUNT ON;

DECLARE @TableName SYSNAME;
DECLARE @Sql       NVARCHAR(MAX);
DECLARE @DiffCount INT;
DECLARE @ErrMsg    NVARCHAR(250);

DECLARE table_cursor CURSOR LOCAL FAST_FORWARD FOR
SELECT v.TableName
FROM (VALUES
    (N'Customers'),
    (N'Tariffs'),
    (N'Accounts'),
    (N'Icps'),
    (N'AccountIcpLinks'),
    (N'MeterReads'),
    (N'Invoices'),
    (N'InvoiceLines'),
    (N'Payments')
) AS v(TableName);

OPEN table_cursor;
FETCH NEXT FROM table_cursor INTO @TableName;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @Sql = N'
        SELECT @DiffOut = COUNT(*)
        FROM (
            (SELECT * FROM dbo.' + QUOTENAME(@TableName) + N' EXCEPT SELECT * FROM snapshot.' + QUOTENAME(@TableName) + N')
            UNION ALL
            (SELECT * FROM snapshot.' + QUOTENAME(@TableName) + N' EXCEPT SELECT * FROM dbo.' + QUOTENAME(@TableName) + N')
        ) AS diff_rows;';

    EXEC sp_executesql @Sql, N'@DiffOut INT OUTPUT', @DiffOut = @DiffCount OUTPUT;

    IF @DiffCount <> 0
    BEGIN
        CLOSE table_cursor;
        DEALLOCATE table_cursor;
        SET @ErrMsg = CONCAT('ROLLBACK ASSERTION FAILED: Table dbo.', @TableName, ' has ', @DiffCount, ' differing row(s) vs pre-fix snapshot.');
        THROW 51000, @ErrMsg, 1;
    END;

    FETCH NEXT FROM table_cursor INTO @TableName;
END;

CLOSE table_cursor;
DEALLOCATE table_cursor;

PRINT 'PASS: All 9 business tables match pre-fix snapshot with 0 differing rows.';
GO
