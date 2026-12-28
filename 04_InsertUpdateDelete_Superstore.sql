USE Inspire11_Phase1;
GO

CREATE OR ALTER PROCEDURE Staging.usp_InsertUpdateDelete_Superstore
    @SourceSchema NVARCHAR(128) = N'Landing',
    @SourceTable  NVARCHAR(128) = N'Superstore',
    @TargetSchema NVARCHAR(128) = N'Staging',
    @TargetTable  NVARCHAR(128) = N'Superstore'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProcName     NVARCHAR(100) = LEFT(
                                COALESCE(
                                    OBJECT_SCHEMA_NAME(@@PROCID) + N'.' + OBJECT_NAME(@@PROCID),
                                    N'Staging.usp_InsertUpdateDelete_Superstore'
                                ), 100);
    DECLARE @SourceName   NVARCHAR(100) = LEFT(@SourceSchema + N'.' + @SourceTable, 100);
    DECLARE @TargetName   NVARCHAR(100) = LEFT(@TargetSchema + N'.' + @TargetTable, 100);
    DECLARE @SourceQuoted NVARCHAR(520) = QUOTENAME(@SourceSchema) + N'.' + QUOTENAME(@SourceTable);
    DECLARE @TargetQuoted NVARCHAR(520) = QUOTENAME(@TargetSchema) + N'.' + QUOTENAME(@TargetTable);
    DECLARE @SQL          NVARCHAR(MAX);
    DECLARE @RowsAffected INT = 0;

    BEGIN TRY
        IF @SourceQuoted IS NULL OR @TargetQuoted IS NULL
            THROW 50001, N'Source and target schema/table names cannot be NULL.', 1;

        SET @SQL =
            CAST(N'DECLARE @UpdatedRows INT = 0, @InsertedRows INT = 0, @DeletedRows INT = 0; ' AS NVARCHAR(MAX)) +
            N'UPDATE T ' +
            N'SET ' +
            N'    T.Order_ID      = S.Order_ID, ' +
            N'    T.Order_Date    = S.Order_Date, ' +
            N'    T.Ship_Date     = S.Ship_Date, ' +
            N'    T.Ship_Mode     = S.Ship_Mode, ' +
            N'    T.Customer_ID   = S.Customer_ID, ' +
            N'    T.Customer_Name = S.Customer_Name, ' +
            N'    T.Segment       = S.Segment, ' +
            N'    T.Country       = S.Country, ' +
            N'    T.City          = S.City, ' +
            N'    T.State         = S.State, ' +
            N'    T.Postal_Code   = S.Postal_Code, ' +
            N'    T.Region        = S.Region, ' +
            N'    T.Product_ID    = S.Product_ID, ' +
            N'    T.Category      = S.Category, ' +
            N'    T.Sub_Category  = S.Sub_Category, ' +
            N'    T.Product_Name  = S.Product_Name, ' +
            N'    T.Sales         = S.Sales, ' +
            N'    T.Quantity      = S.Quantity, ' +
            N'    T.Discount      = S.Discount, ' +
            N'    T.Profit        = S.Profit ' +
            N'FROM ' + @TargetQuoted + N' AS T ' +
            N'INNER JOIN ' + @SourceQuoted + N' AS S ' +
            N'    ON T.Row_ID = S.Row_ID ' +
            N'WHERE EXISTS ( ' +
            N'    SELECT ' +
            N'        S.Order_ID, S.Order_Date, S.Ship_Date, S.Ship_Mode, ' +
            N'        S.Customer_ID, S.Customer_Name, S.Segment, S.Country, ' +
            N'        S.City, S.State, S.Postal_Code, S.Region, ' +
            N'        S.Product_ID, S.Category, S.Sub_Category, S.Product_Name, ' +
            N'        S.Sales, S.Quantity, S.Discount, S.Profit ' +
            N'    EXCEPT ' +
            N'    SELECT ' +
            N'        T.Order_ID, T.Order_Date, T.Ship_Date, T.Ship_Mode, ' +
            N'        T.Customer_ID, T.Customer_Name, T.Segment, T.Country, ' +
            N'        T.City, T.State, T.Postal_Code, T.Region, ' +
            N'        T.Product_ID, T.Category, T.Sub_Category, T.Product_Name, ' +
            N'        T.Sales, T.Quantity, T.Discount, T.Profit ' +
            N'); ' +
            N'SET @UpdatedRows = @@ROWCOUNT; ' +
            N'INSERT INTO ' + @TargetQuoted + N' ( ' +
            N'    Row_ID, Order_ID, Order_Date, Ship_Date, Ship_Mode, ' +
            N'    Customer_ID, Customer_Name, Segment, Country, City, ' +
            N'    State, Postal_Code, Region, Product_ID, Category, ' +
            N'    Sub_Category, Product_Name, Sales, Quantity, Discount, Profit ' +
            N') ' +
            N'SELECT ' +
            N'    S.Row_ID, S.Order_ID, S.Order_Date, S.Ship_Date, S.Ship_Mode, ' +
            N'    S.Customer_ID, S.Customer_Name, S.Segment, S.Country, S.City, ' +
            N'    S.State, S.Postal_Code, S.Region, S.Product_ID, S.Category, ' +
            N'    S.Sub_Category, S.Product_Name, S.Sales, S.Quantity, S.Discount, S.Profit ' +
            N'FROM ' + @SourceQuoted + N' AS S ' +
            N'LEFT JOIN ' + @TargetQuoted + N' AS T ' +
            N'    ON S.Row_ID = T.Row_ID ' +
            N'WHERE T.Row_ID IS NULL; ' +
            N'SET @InsertedRows = @@ROWCOUNT; ' +
            N'DELETE T ' +
            N'FROM ' + @TargetQuoted + N' AS T ' +
            N'LEFT JOIN ' + @SourceQuoted + N' AS S ' +
            N'    ON T.Row_ID = S.Row_ID ' +
            N'WHERE S.Row_ID IS NULL; ' +
            N'SET @DeletedRows = @@ROWCOUNT; ' +
            N'SET @RowCountOut = @UpdatedRows + @InsertedRows + @DeletedRows;';

        BEGIN TRANSACTION;

        EXEC sys.sp_executesql
            @stmt        = @SQL,
            @params      = N'@RowCountOut INT OUTPUT',
            @RowCountOut = @RowsAffected OUTPUT;

        COMMIT TRANSACTION;

        INSERT INTO Audit.ETL_Log
            (ProcedureName, SourceTable, TargetTable, Status, RowsAffected, ErrorNumber, ErrorMessage, LoggedAt)
        VALUES
            (@ProcName, @SourceName, @TargetName, N'SUCCESS', @RowsAffected, NULL, NULL, SYSDATETIME());
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        INSERT INTO Audit.ETL_Log
            (ProcedureName, SourceTable, TargetTable, Status, RowsAffected, ErrorNumber, ErrorMessage, LoggedAt)
        VALUES
            (@ProcName, @SourceName, @TargetName, N'FAILED', 0, ERROR_NUMBER(), ERROR_MESSAGE(), SYSDATETIME());

        THROW;
    END CATCH
END;
GO